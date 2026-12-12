import XCTest
import MathEditorCore
import PaperCalcUI

final class PolynomialGraphTests: XCTestCase {
    func testScaledQuarticPreservesStationaryExtrema() throws {
        let x = FormulaNode.variable("x")
        let numerator: [FormulaNode] = [.power([x], [.number("4")]), .operatorSymbol("-"), .power([x], [.number("2")])]
        for denominator in ["1", "1000000", "10000000000000", "1000000000000000"] {
            for negative in [false, true] {
                let fraction = FormulaNode.fraction(numerator, [.number(denominator)])
                let expression: [FormulaNode] = negative ? [.operatorSymbol("-"), fraction] : [fraction]
                let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: expression, cursor: Cursor()))
                let features = graph.features(in: GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 1))
                let expected: PolynomialGraphFeature.Kind = negative ? .minimum : .maximum
                XCTAssertTrue(features.contains { $0.kind == expected && $0.x == 0 && $0.y == 0 }, "denominator=\(denominator), negative=\(negative)")
                XCTAssertFalse(features.contains { $0.kind == (negative ? .maximum : .minimum) && $0.x == 0 })
            }
        }
    }
    func testSmallScaledCubicRetainsAllRationalRootsAndIntersections() throws {
        let x = FormulaNode.variable("x")
        func factor(_ coefficient: String, _ constant: String) -> FormulaNode {
            .paren([.number(coefficient), x, .operatorSymbol("-"), .number(constant)], close: .real)
        }
        let factors = [factor("2", "1"), factor("3", "1"), factor("4", "1")]
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let view = GraphViewport(xMin: 0, xMax: 1, yMin: -1, yMax: 1)
        for negative in [false, true] {
            let fraction = FormulaNode.fraction(factors, [.number("1000000000000000")])
            let expression: [FormulaNode] = negative ? [.operatorSymbol("-"), fraction] : [fraction]
            let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: expression, cursor: Cursor()))
            let roots = graph.features(in: view).filter { $0.kind == .root }.map(\.x).sorted()
            let intersections = graph.intersections(with: zero, in: view).map(\.x).sorted()
            for found in [roots, intersections] {
                XCTAssertEqual(found.count, 3, "negative = \(negative)")
                if found.count == 3 {
                    for (actual, expected) in zip(found, [0.25, 1.0 / 3, 0.5]) {
                        XCTAssertEqual(actual, expected, accuracy: 1e-12)
                    }
                }
            }
        }
    }
    func testCubicRootsAreStableWhenPolynomialIsScaledDown() throws {
        let x = FormulaNode.variable("x")
        func factor(_ coefficient: String, _ constant: String) -> FormulaNode {
            .paren([.number(coefficient), x, .operatorSymbol("-"), .number(constant)], close: .real)
        }
        let factors = [factor("2", "1"), FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")], close: .real)]
        let normal = try PolynomialGraph(snapshot: EditorSnapshot(expression: factors, cursor: Cursor()))
        let scaled = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.fraction(factors, [.number("1000000000000000")])], cursor: Cursor()))
        let view = GraphViewport(xMin: 0, xMax: 1, yMin: -1, yMax: 1)
        let normalRoots = normal.features(in: view).filter { $0.kind == .root }.map(\.x).sorted()
        let scaledRoots = scaled.features(in: view).filter { $0.kind == .root }.map(\.x).sorted()
        XCTAssertEqual(normalRoots, [0.5])
        XCTAssertEqual(scaledRoots.count, normalRoots.count)
        for (actual, expected) in zip(scaledRoots, normalRoots) { XCTAssertEqual(actual, expected, accuracy: 1e-12) }
        let noRationalFactor: [FormulaNode] = [.power([x], [.number("3")]), .operatorSymbol("+"), x, .operatorSymbol("+"), .number("1")]
        let noMarker = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.fraction(noRationalFactor, [.number("1000000000000000")])], cursor: Cursor()))
        XCTAssertTrue(noMarker.features(in: view).filter { $0.kind == .root }.isEmpty)
    }
    func testCubicBoundedRationalAndLargeIntegerFactors() throws {
        let x = FormulaNode.variable("x")
        func factor(_ coefficient: String, _ constant: String) -> FormulaNode {
            .paren([.number(coefficient), x, .operatorSymbol("-"), .number(constant)], close: .real)
        }
        let rational = try PolynomialGraph(snapshot: EditorSnapshot(expression: [factor("2", "1"), factor("3", "1"), factor("4", "1")], cursor: Cursor()))
        let view = GraphViewport(xMin: 0, xMax: 1, yMin: -2, yMax: 2)
        let roots = rational.features(in: view).filter { $0.kind == .root }.map(\.x).sorted()
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let intersections = rational.intersections(with: zero, in: view).map(\.x).sorted()
        XCTAssertEqual(roots.count, 3)
        XCTAssertEqual(intersections.count, 3)
        if roots.count == 3 {
            for (actual, expected) in zip(roots, [0.25, 1.0 / 3, 0.5]) { XCTAssertEqual(actual, expected, accuracy: 1e-12) }
        }
        if intersections.count == 3 {
            for (actual, expected) in zip(intersections, [0.25, 1.0 / 3, 0.5]) { XCTAssertEqual(actual, expected, accuracy: 1e-12) }
        }
        let single = try PolynomialGraph(snapshot: EditorSnapshot(expression: [factor("1", "50"), .paren([.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")], close: .real)], cursor: Cursor()))
        let wide = GraphViewport(xMin: -60, xMax: 60, yMin: -1, yMax: 1)
        XCTAssertEqual(single.features(in: wide).filter { $0.kind == .root }.map(\.x), [50])
    }
    func testQuarticDistinctDoubleRootsAgainstConstructedReference() throws {
        let x = FormulaNode.variable("x")
        func square(_ root: Int) -> FormulaNode {
            let base: FormulaNode = root == 0 ? x : .paren([x, .operatorSymbol(root > 0 ? "-" : "+"), .number(String(abs(root)))], close: .real)
            return .power([base], [.number("2")])
        }
        let viewport = GraphViewport(xMin: -3, xMax: 3, yMin: -1, yMax: 100)
        for a in -2...1 {
            for b in (a + 1)...2 {
                let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square(a), square(b)], cursor: Cursor()))
                let features = graph.features(in: viewport)
                let roots = features.filter { $0.kind == .root }.map(\.x).sorted()
                let minima = features.filter { $0.kind == .minimum }.sorted { $0.x < $1.x }
                let maxima = features.filter { $0.kind == .maximum }
                XCTAssertEqual(roots, [Double(a), Double(b)], "a=\(a), b=\(b)")
                XCTAssertEqual(minima.count, 2, "a=\(a), b=\(b)")
                if minima.count == 2 {
                    XCTAssertEqual(minima[0].x, Double(a), accuracy: 1e-10)
                    XCTAssertEqual(minima[1].x, Double(b), accuracy: 1e-10)
                    XCTAssertEqual(minima[0].y, 0, accuracy: 1e-10)
                    XCTAssertEqual(minima[1].y, 0, accuracy: 1e-10)
                }
                XCTAssertEqual(maxima.count, 1, "a=\(a), b=\(b)")
                if let maximum = maxima.first {
                    XCTAssertEqual(maximum.x, Double(a + b) / 2, accuracy: 1e-10)
                    XCTAssertEqual(maximum.y, pow(Double(b - a), 4) / 16, accuracy: 1e-10)
                }
            }
        }
    }
    func testCubicRootsAgainstConstructedIntegerReference() throws {
        let x = FormulaNode.variable("x")
        func factor(_ root: Int) -> FormulaNode {
            if root == 0 { return x }
            return .paren([x, .operatorSymbol(root > 0 ? "-" : "+"), .number(String(abs(root)))], close: .real)
        }
        let viewport = GraphViewport(xMin: -4, xMax: 4, yMin: -10, yMax: 10)
        for a in -3...3 {
            for b in a...3 {
                for c in b...3 {
                    let snapshot = EditorSnapshot(expression: [factor(a), factor(b), factor(c)], cursor: Cursor())
                    let graph = try PolynomialGraph(snapshot: snapshot)
                    let actual = graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted()
                    let expected = Array(Set([a, b, c])).sorted().map(Double.init)
                    XCTAssertEqual(actual.count, expected.count, "roots: \(a), \(b), \(c); got \(actual)")
                    if actual.count == expected.count {
                        for (found, reference) in zip(actual, expected) {
                            XCTAssertEqual(found, reference, accuracy: 1e-10, "roots: \(a), \(b), \(c)")
                        }
                    }
                    if a == -1 && b == 0 && c == 1 {
                        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
                        XCTAssertEqual(graph.intersections(with: zero, in: viewport).map(\.x).sorted(), [-1, 0, 1])
                    }
                }
            }
        }
    }
    func testQuarticRationalStationaryRootsAndIntersections() throws {
        let x = FormulaNode.variable("x")
        func squared(_ sign: String, _ numerator: String) -> FormulaNode {
            let fraction = FormulaNode.fraction([.number(numerator)], [.number("3")])
            return .power([.paren([x, .operatorSymbol(sign), fraction], close: .real)], [.number("2")])
        }
        let first = squared("-", "1"), second = squared("+", "2")
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 2)
        let roots = graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted()
        XCTAssertEqual(roots.count, 2)
        if roots.count == 2 { XCTAssertEqual(roots[0], -2.0 / 3.0, accuracy: 1e-12); XCTAssertEqual(roots[1], 1.0 / 3.0, accuracy: 1e-12) }
        XCTAssertEqual(graph.intersections(with: zero, in: viewport).count, 2)
        let narrow = GraphViewport(xMin: 0.3, xMax: 0.4, yMin: -1e-18, yMax: 1e-18)
        let narrowFeatures = graph.features(in: narrow)
        XCTAssertEqual(narrowFeatures.filter { $0.kind == .minimum && $0.x == 1.0 / 3.0 && $0.y == 0 }.count, 1)
        XCTAssertEqual(narrowFeatures.filter { $0.kind == .root && $0.x == 1.0 / 3.0 && $0.y == 0 }.count, 1)
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(positive.features(in: viewport).filter { $0.kind == .root }.isEmpty)
    }
    func testQuarticDyadicStationaryRootsAndIntersections() throws {
        let x = FormulaNode.variable("x")
        func squared(_ sign: String, _ numerator: String) -> FormulaNode {
            let fraction = FormulaNode.fraction([.number(numerator)], [.number("2")])
            return .power([.paren([x, .operatorSymbol(sign), fraction], close: .real)], [.number("2")])
        }
        let first = squared("-", "1"), second = squared("+", "3")
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -2, xMax: 1, yMin: -1, yMax: 10)
        XCTAssertEqual(graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted(), [-1.5, 0.5])
        XCTAssertEqual(graph.intersections(with: zero, in: viewport).map(\.x).sorted(), [-1.5, 0.5])
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(positive.features(in: viewport).filter { $0.kind == .root }.isEmpty)
    }
    func testQuarticDistinctIntegerStationaryRootsAndIntersections() throws {
        let x = FormulaNode.variable("x")
        func squared(_ sign: String, _ number: String) -> FormulaNode {
            .power([.paren([x, .operatorSymbol(sign), .number(number)], close: .real)], [.number("2")])
        }
        let first = squared("-", "1"), second = squared("+", "2")
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -3, xMax: 2, yMin: -1, yMax: 10)
        XCTAssertEqual(graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted(), [-2, 1])
        XCTAssertEqual(graph.intersections(with: zero, in: viewport).map(\.x).sorted(), [-2, 1])
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [first, second, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(positive.features(in: viewport).filter { $0.kind == .root }.isEmpty)
        let outside = GraphViewport(xMin: 0, xMax: 2, yMin: -1, yMax: 10)
        XCTAssertEqual(graph.features(in: outside).filter { $0.kind == .root }.map(\.x), [1])
    }
    func testCubicIntegerCandidateFindsAllRoots() throws {
        let x = FormulaNode.variable("x")
        func factor(_ number: String) -> FormulaNode { .paren([x, .operatorSymbol("-"), .number(number)], close: .real) }
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [factor("1"), factor("2"), factor("4")], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: 0, xMax: 5, yMin: -20, yMax: 20)
        XCTAssertEqual(graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted(), [1, 2, 4])
        XCTAssertEqual(graph.intersections(with: zero, in: viewport).map(\.x).sorted(), [1, 2, 4])
        let small = GraphViewport(xMin: 3, xMax: 5, yMin: -20, yMax: 20)
        XCTAssertEqual(graph.features(in: small).filter { $0.kind == .root }.map(\.x), [4])
    }
    func testCubicExactCandidateFactorFindsOtherRoots() throws {
        let x = FormulaNode.variable("x")
        func factor(_ sign: String, _ number: String) -> FormulaNode { .paren([x, .operatorSymbol(sign), .number(number)], close: .real) }
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [factor("+", "1"), factor("-", "1"), factor("-", "3")], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -2, xMax: 4, yMin: -10, yMax: 10)
        XCTAssertEqual(graph.features(in: viewport).filter { $0.kind == .root }.map(\.x).sorted(), [-1, 1, 3])
        XCTAssertEqual(graph.intersections(with: zero, in: viewport).map(\.x).sorted(), [-1, 1, 3])
        let onlyLast = GraphViewport(xMin: 2, xMax: 4, yMin: -10, yMax: 10)
        XCTAssertEqual(graph.features(in: onlyLast).filter { $0.kind == .root }.map(\.x), [3])
        let nonfactor = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.power([x], [.number("3")]), .operatorSymbol("+"), .power([x], [.number("2")]), .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(nonfactor.features(in: viewport).filter { $0.kind == .root }.isEmpty)
    }
    func testShiftedCubicRootAndQuarticStationaryPoint() throws {
        let x = FormulaNode.variable("x")
        let shifted = FormulaNode.paren([x, .operatorSymbol("-"), .number("1")], close: .real)
        let cube = FormulaNode.power([shifted], [.number("3")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cube], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        XCTAssertEqual(graph.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x), [1])
        XCTAssertFalse(graph.features(in: .defaultViewport).contains { $0.kind == .minimum || $0.kind == .maximum })
        XCTAssertEqual(graph.intersections(with: zero, in: .defaultViewport).map(\.x), [1])
        let linearPlusCube = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cube, .operatorSymbol("+"), shifted], cursor: Cursor()))
        XCTAssertEqual(linearPlusCube.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x), [1])
        let quartic = FormulaNode.power([shifted], [.number("4")])
        let square = FormulaNode.power([shifted], [.number("2")])
        let withMinimum = try PolynomialGraph(snapshot: EditorSnapshot(expression: [quartic, .operatorSymbol("+"), square], cursor: Cursor()))
        let minimumFeatures = withMinimum.features(in: .defaultViewport)
        XCTAssertEqual(minimumFeatures.filter { $0.kind == .minimum && $0.x == 1 && $0.y == 0 }.count, 1)
        XCTAssertEqual(minimumFeatures.filter { $0.kind == .root && $0.x == 1 && $0.y == 0 }.count, 1)
        XCTAssertEqual(withMinimum.intersections(with: zero, in: .defaultViewport).map(\.x), [1])
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [quartic, .operatorSymbol("+"), square, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(positive.features(in: .defaultViewport).filter { $0.kind == .root }.isEmpty)
        let shiftedUp = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cube, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertFalse(shiftedUp.features(in: .defaultViewport).contains { $0.kind == .root && $0.x == 1 })
    }
    func testShiftedQuarticMarksExactRootAndTangentIntersection() throws {
        let x = FormulaNode.variable("x")
        let fourth = FormulaNode.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("4")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [fourth], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let features = graph.features(in: .defaultViewport)
        XCTAssertTrue(features.contains { $0.kind == .minimum && $0.x == 1 && $0.y == 0 })
        XCTAssertEqual(features.filter { $0.kind == .root }.map(\.x), [1])
        XCTAssertEqual(graph.intersections(with: zero, in: .defaultViewport).map(\.x), [1])
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [fourth, .operatorSymbol("+"), .number("0.000001")], cursor: Cursor()))
        XCTAssertTrue(positive.features(in: .defaultViewport).filter { $0.kind == .root }.isEmpty)
        XCTAssertTrue(positive.intersections(with: zero, in: .defaultViewport).isEmpty)
        let outside = GraphViewport(xMin: -2, xMax: 0, yMin: -1, yMax: 1)
        XCTAssertTrue(graph.features(in: outside).filter { $0.kind == .root }.isEmpty)
    }
    func testZeroFactorRetainsSupportedHighDegreeRoots() throws {
        let x = FormulaNode.variable("x")
        let shifted = FormulaNode.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("5")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [x, shifted], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        XCTAssertEqual(graph.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x).sorted(), [0, 1])
        XCTAssertEqual(graph.intersections(with: zero, in: .defaultViewport).map(\.x).sorted(), [0, 1])
        let outside = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(graph.features(in: outside).filter { $0.kind == .root }.map(\.x), [1])
    }
    func testShiftedOddDegreeCrossingRootAndIntersection() throws {
        let x = FormulaNode.variable("x")
        let shifted = FormulaNode.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("5")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shifted], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let features = graph.features(in: .defaultViewport)
        XCTAssertTrue(features.contains { $0.kind == .root && $0.x == 1 && $0.y == 0 })
        XCTAssertFalse(features.contains { $0.kind == .minimum || $0.kind == .maximum })
        XCTAssertEqual(graph.intersections(with: zero, in: .defaultViewport).map(\.x), [1])
        let shiftedUp = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shifted, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertFalse(shiftedUp.features(in: .defaultViewport).contains { $0.kind == .root && $0.x == 1 })
        let outside = GraphViewport(xMin: -2, xMax: 0, yMin: -2, yMax: 2)
        XCTAssertFalse(graph.features(in: outside).contains { $0.kind == .root })
    }
    func testShiftedHighDegreeExtremumAlsoMarksExactRootAndIntersection() throws {
        let x = FormulaNode.variable("x")
        let shifted = FormulaNode.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("6")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shifted], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let features = graph.features(in: .defaultViewport)
        XCTAssertTrue(features.contains { $0.kind == .minimum && $0.x == 1 && $0.y == 0 })
        XCTAssertTrue(features.contains { $0.kind == .root && $0.x == 1 && $0.y == 0 })
        XCTAssertEqual(graph.intersections(with: zero, in: .defaultViewport).map(\.x), [1])
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shifted, .operatorSymbol("+"), .number("0.000001")], cursor: Cursor()))
        XCTAssertFalse(positive.features(in: .defaultViewport).contains { $0.kind == .root })
        XCTAssertTrue(positive.intersections(with: zero, in: .defaultViewport).isEmpty)
        let aboveAxis = GraphViewport(xMin: 0, xMax: 2, yMin: 0.1, yMax: 2)
        XCTAssertFalse(graph.features(in: aboveAxis).contains { $0.kind == .root || $0.kind == .minimum })
    }
    func testShiftedHighDegreeFlatExtrema() throws {
        let x = FormulaNode.variable("x")
        func power(_ sign: String, _ offset: String, _ exponent: String) -> FormulaNode {
            .power([.paren([x, .operatorSymbol(sign), .number(offset)], close: .real)], [.number(exponent)])
        }
        let minimum = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power("-", "1", "6"), .operatorSymbol("+"), .number("2")], cursor: Cursor()))
        XCTAssertTrue(minimum.features(in: .defaultViewport).contains { $0.kind == .minimum && $0.x == 1 && $0.y == 2 })
        let maximum = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), power("+", "1", "6"), .operatorSymbol("+"), .number("3")], cursor: Cursor()))
        XCTAssertTrue(maximum.features(in: .defaultViewport).contains { $0.kind == .maximum && $0.x == -1 && $0.y == 3 })
        let nonflat = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power("-", "1", "6"), .operatorSymbol("+"), power("-", "1", "2")], cursor: Cursor()))
        XCTAssertTrue(nonflat.features(in: .defaultViewport).contains { $0.kind == .minimum && $0.x == 1 && $0.y == 0 })
        let fourthOrder = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power("-", "1", "6"), .operatorSymbol("-"), power("-", "1", "4")], cursor: Cursor()))
        XCTAssertTrue(fourthOrder.features(in: .defaultViewport).contains { $0.kind == .maximum && $0.x == 1 && $0.y == 0 })
        let inflection = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power("-", "1", "6"), .operatorSymbol("+"), power("-", "1", "3")], cursor: Cursor()))
        XCTAssertFalse(inflection.features(in: .defaultViewport).contains { $0.kind == .minimum || $0.kind == .maximum })
        let outside = GraphViewport(xMin: -2, xMax: 0, yMin: -5, yMax: 5)
        XCTAssertFalse(minimum.features(in: outside).contains { $0.kind == .minimum })
        let odd = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power("-", "1", "5")], cursor: Cursor()))
        XCTAssertFalse(odd.features(in: .defaultViewport).contains { $0.kind == .minimum || $0.kind == .maximum })
    }
    func testCompilesEditorPolynomialAndEvaluatesPoints() throws {
        let nodes: [FormulaNode] = [.fraction([.number("1")], [.number("2")]), .power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(graph.exactCoefficients, ["-1", "0", "1/2"])
        XCTAssertEqual(try XCTUnwrap(graph.value(at: -2)), 1, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(graph.value(at: 0)), -1, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(graph.value(at: 3)), 3.5, accuracy: 1e-12)
        XCTAssertNil(graph.value(at: .infinity))
        XCTAssertNil(graph.value(at: .greatestFiniteMagnitude))
    }
    func testQuarticExtremaAndFlatPoints() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(4), .operatorSymbol("-"), .number("2"), power(2)], cursor: Cursor()))
        let features = graph.features(in: .defaultViewport)
        let minima = features.filter { $0.kind == .minimum }.sorted { $0.x < $1.x }
        XCTAssertEqual(minima.count, 2)
        if minima.count == 2 {
            XCTAssertEqual(minima[0].x, -1, accuracy: 1e-12)
            XCTAssertEqual(minima[1].x, 1, accuracy: 1e-12)
            XCTAssertEqual(minima[0].y, -1, accuracy: 1e-12)
            XCTAssertEqual(minima[1].y, -1, accuracy: 1e-12)
        }
        let maximum = try XCTUnwrap(features.first { $0.kind == .maximum })
        XCTAssertEqual(maximum.x, 0, accuracy: 1e-12)
        XCTAssertEqual(maximum.y, 0, accuracy: 1e-12)
        let flat = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(4)], cursor: Cursor()))
        XCTAssertTrue(flat.features(in: .defaultViewport).contains { $0.kind == .minimum && $0.x == 0 && $0.y == 0 })
        XCTAssertTrue(flat.features(in: .defaultViewport).contains { $0.kind == .root && $0.x == 0 })
        let repeated = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(4), .operatorSymbol("-"), .number("2"), power(3), .operatorSymbol("+"), power(2)], cursor: Cursor()))
        let repeatedFeatures = repeated.features(in: .defaultViewport)
        XCTAssertTrue(repeatedFeatures.contains { $0.kind == .root && $0.x == 1 })
        XCTAssertTrue(repeatedFeatures.contains { $0.kind == .minimum && $0.x == 1 })
    }
    func testShiftedQuarticFlatExtremaRequireExactVerification() throws {
        let x = FormulaNode.variable("x")
        func shiftedPower(_ sign: String, _ offset: String, _ exponent: String) -> FormulaNode {
            .power([.paren([x, .operatorSymbol(sign), .number(offset)], close: .real)], [.number(exponent)])
        }
        let positive = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shiftedPower("-", "1", "4")], cursor: Cursor()))
        let minimum = try XCTUnwrap(positive.features(in: .defaultViewport).first { $0.kind == .minimum })
        XCTAssertEqual(minimum.x, 1, accuracy: 1e-12)
        XCTAssertEqual(minimum.y, 0, accuracy: 1e-12)
        let negative = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), shiftedPower("+", "2", "4"), .operatorSymbol("+"), .number("3")], cursor: Cursor()))
        let maximum = try XCTUnwrap(negative.features(in: .defaultViewport).first { $0.kind == .maximum })
        XCTAssertEqual(maximum.x, -2, accuracy: 1e-12)
        XCTAssertEqual(maximum.y, 3, accuracy: 1e-12)
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let fractional = FormulaNode.power([.paren([x, .operatorSymbol("-"), half], close: .real)], [.number("4")])
        let fractionalGraph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [fractional], cursor: Cursor()))
        let fractionalMinimum = try XCTUnwrap(fractionalGraph.features(in: .defaultViewport).first { $0.kind == .minimum })
        XCTAssertEqual(fractionalMinimum.x, 0.5, accuracy: 1e-12)
        XCTAssertEqual(fractionalMinimum.y, 0, accuracy: 1e-12)
        let third = FormulaNode.fraction([.number("1")], [.number("3")])
        let thirdsPower = FormulaNode.power([.paren([x, .operatorSymbol("-"), third], close: .real)], [.number("4")])
        let thirdsGraph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [thirdsPower], cursor: Cursor()))
        let thirdsMinimum = try XCTUnwrap(thirdsGraph.features(in: .defaultViewport).first { $0.kind == .minimum })
        XCTAssertEqual(thirdsMinimum.x, 1.0 / 3.0, accuracy: 1e-12)
        XCTAssertEqual(thirdsMinimum.y, 0, accuracy: 1e-12)
        let outside = GraphViewport(xMin: -1, xMax: 0, yMin: -2, yMax: 4)
        XCTAssertFalse(positive.features(in: outside).contains { $0.kind == .minimum })
        let notFlat = try PolynomialGraph(snapshot: EditorSnapshot(expression: [shiftedPower("-", "1", "4"), .operatorSymbol("+"), shiftedPower("-", "1", "3")], cursor: Cursor()))
        XCTAssertFalse(notFlat.features(in: .defaultViewport).contains { $0.x == 0.75 && ($0.kind == .minimum || $0.kind == .maximum) })
    }
    func testHighDegreeOriginExtremaFromLowestNonzeroTerm() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        let maximum = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), power(6), .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(maximum.features(in: .defaultViewport).contains { $0.kind == .maximum && $0.x == 0 && $0.y == 1 })
        let minimum = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(16)], cursor: Cursor()))
        XCTAssertTrue(minimum.features(in: .defaultViewport).contains { $0.kind == .minimum && $0.x == 0 && $0.y == 0 })
        XCTAssertTrue(minimum.features(in: .defaultViewport).contains { $0.kind == .root && $0.x == 0 })
        let mixed = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(6), .operatorSymbol("-"), power(4)], cursor: Cursor()))
        XCTAssertTrue(mixed.features(in: .defaultViewport).contains { $0.kind == .maximum && $0.x == 0 })
        let inflection = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(6), .operatorSymbol("+"), power(3)], cursor: Cursor()))
        XCTAssertFalse(inflection.features(in: .defaultViewport).contains { $0.kind == .minimum || $0.kind == .maximum })
        let outside = GraphViewport(xMin: 1, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertFalse(maximum.features(in: outside).contains { $0.kind == .maximum })
    }
    func testFlatOriginExtremaUseExactDerivativeOrder() throws {
        let x = FormulaNode.variable("x")
        let fourth = FormulaNode.power([x], [.number("4")])
        let negative = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), fourth, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        let maximum = try XCTUnwrap(negative.features(in: .defaultViewport).first { $0.kind == .maximum })
        XCTAssertEqual(maximum.x, 0)
        XCTAssertEqual(maximum.y, 1)
        let outside = GraphViewport(xMin: 1, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertFalse(negative.features(in: outside).contains { $0.kind == .maximum })
        let cube = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.power([x], [.number("3")])], cursor: Cursor()))
        XCTAssertFalse(cube.features(in: .defaultViewport).contains { $0.kind == .minimum || $0.kind == .maximum })
        let tiny = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), .number("0.000000000000000001"), fourth], cursor: Cursor()))
        XCTAssertTrue(tiny.features(in: .defaultViewport).contains { $0.kind == .maximum && $0.x == 0 })
    }
    func testQuarticExtremaAgainstConstructedReference() throws {
        let x = FormulaNode.variable("x")
        let fourth = FormulaNode.power([x], [.number("4")])
        let square = FormulaNode.power([x], [.number("2")])
        let viewport = GraphViewport(xMin: -6, xMax: 6, yMin: -1, yMax: 1000)
        for a in 1...5 {
            let nodes: [FormulaNode] = [fourth, .operatorSymbol("-"), .number(String(2 * a * a)), square, .operatorSymbol("+"), .number(String(a * a * a * a))]
            let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
            let features = graph.features(in: viewport)
            let minima = features.filter { $0.kind == .minimum }.sorted { $0.x < $1.x }
            XCTAssertEqual(minima.count, 2, "a=\(a)")
            if minima.count == 2 {
                XCTAssertEqual(minima[0].x, Double(-a), accuracy: 1e-10)
                XCTAssertEqual(minima[1].x, Double(a), accuracy: 1e-10)
                XCTAssertEqual(minima[0].y, 0, accuracy: 1e-10)
                XCTAssertEqual(minima[1].y, 0, accuracy: 1e-10)
            }
            let maximum = try XCTUnwrap(features.first { $0.kind == .maximum })
            XCTAssertEqual(maximum.x, 0, accuracy: 1e-10)
            XCTAssertEqual(maximum.y, Double(a * a * a * a), accuracy: 1e-10)
        }
    }
    func testQuadraticVertexOnViewportBoundaryUsesExactY() throws {
        let x = FormulaNode.variable("x")
        let fifth = FormulaNode.fraction([.number("1")], [.number("5")])
        let shifted = FormulaNode.paren([x, .operatorSymbol("-"), fifth], close: .real)
        let square = FormulaNode.power([shifted], [.number("2")])
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -1, xMax: 1, yMin: 0, yMax: 1)
        let minimum = try XCTUnwrap(graph.features(in: viewport).first { $0.kind == .minimum })
        XCTAssertEqual(minimum.x, 1.0 / 5.0, accuracy: 1e-12)
        XCTAssertEqual(minimum.y, 0)
        let negative = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), square], cursor: Cursor()))
        let negativeViewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 0)
        let maximum = try XCTUnwrap(negative.features(in: negativeViewport).first { $0.kind == .maximum })
        XCTAssertEqual(maximum.y, 0)
    }
    func testCubicExtremaAndStationaryInflection() throws {
        let x = FormulaNode.variable("x")
        let cube = FormulaNode.power([x], [.number("3")])
        let nodes: [FormulaNode] = [cube, .operatorSymbol("-"), .number("3"), x, .operatorSymbol("+"), .number("1")]
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        let features = graph.features(in: .defaultViewport)
        let maximum = try XCTUnwrap(features.first { $0.kind == .maximum })
        let minimum = try XCTUnwrap(features.first { $0.kind == .minimum })
        XCTAssertEqual(maximum.x, -1, accuracy: 1e-12)
        XCTAssertEqual(maximum.y, 3, accuracy: 1e-12)
        XCTAssertEqual(minimum.x, 1, accuracy: 1e-12)
        XCTAssertEqual(minimum.y, -1, accuracy: 1e-12)
        let clipped = GraphViewport(xMin: -2, xMax: 0, yMin: 2, yMax: 4)
        XCTAssertEqual(graph.features(in: clipped).filter { $0.kind == .maximum }.count, 1)
        XCTAssertTrue(graph.features(in: clipped).filter { $0.kind == .minimum }.isEmpty)
        let inflection = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cube], cursor: Cursor()))
        XCTAssertTrue(inflection.features(in: .defaultViewport).allSatisfy { $0.kind == .root })
        let monotonic = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cube, .operatorSymbol("+"), x], cursor: Cursor()))
        XCTAssertTrue(monotonic.features(in: .defaultViewport).allSatisfy { $0.kind == .root })
    }
    func testCubicExtremaAgainstConstructedDerivativeRoots() throws {
        let x = FormulaNode.variable("x")
        let cube = FormulaNode.power([x], [.number("3")])
        let square = FormulaNode.power([x], [.number("2")])
        let viewport = GraphViewport(xMin: -4, xMax: 4, yMin: -500, yMax: 500)
        func term(_ coefficient: Int, _ node: FormulaNode) -> [FormulaNode] {
            [.operatorSymbol(coefficient < 0 ? "-" : "+"), .number(String(abs(coefficient))), node]
        }
        for r in -3...3 {
            for s in (r + 1)...4 {
                let nodes: [FormulaNode] = [.number("2"), cube] + term(-3 * (r + s), square) + term(6 * r * s, x)
                let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
                let features = graph.features(in: viewport)
                let maximum = try XCTUnwrap(features.first { $0.kind == .maximum }, "\(r), \(s)")
                let minimum = try XCTUnwrap(features.first { $0.kind == .minimum }, "\(r), \(s)")
                func expected(_ value: Int) -> Double { Double(2 * value * value * value - 3 * (r + s) * value * value + 6 * r * s * value) }
                XCTAssertEqual(maximum.x, Double(r), accuracy: 1e-10)
                XCTAssertEqual(maximum.y, expected(r), accuracy: 1e-10)
                XCTAssertEqual(minimum.x, Double(s), accuracy: 1e-10)
                XCTAssertEqual(minimum.y, expected(s), accuracy: 1e-10)
            }
        }
    }
    func testHighDegreeRootsWithExactZeroFactors() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        let factorable = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(4), .operatorSymbol("-"), power(2)], cursor: Cursor()))
        XCTAssertTrue(factorable.hasHighDegree)
        let roots = factorable.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x).sorted()
        XCTAssertEqual(roots, [-1, 0, 1])
        let high = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(16), .operatorSymbol("-"), power(14)], cursor: Cursor()))
        XCTAssertEqual(high.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x).sorted(), [-1, 0, 1])
        let partial = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(5), .operatorSymbol("+"), power(2)], cursor: Cursor()))
        XCTAssertEqual(partial.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x).sorted(), [-1, 0])
        let noZero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(3), .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertEqual(noZero.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x), [-1])
        let outside = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(factorable.features(in: outside).filter { $0.kind == .root }.map(\.x), [1])
    }
    func testHigherTermsCancelBeforeIntersectionAnalysis() throws {
        let x = FormulaNode.variable("x")
        let cubic = FormulaNode.power([x], [.number("3")])
        let first = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cubic, .operatorSymbol("+"), x], cursor: Cursor()))
        let second = try PolynomialGraph(snapshot: EditorSnapshot(expression: [cubic, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        let points = first.intersections(with: second, in: .defaultViewport)
        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points.first?.x, 1)
        XCTAssertEqual(points.first?.y, 2)
        let nonCancelling = try PolynomialGraph(snapshot: EditorSnapshot(expression: [x], cursor: Cursor()))
        let zeroIntersection = first.intersections(with: nonCancelling, in: .defaultViewport)
        XCTAssertEqual(zeroIntersection.count, 1)
        XCTAssertEqual(zeroIntersection.first?.x, 0)
        XCTAssertEqual(zeroIntersection.first?.y, 0)
        XCTAssertTrue(first.intersections(with: first, in: .defaultViewport).isEmpty)
    }
    func testHighDegreeIntersectionZeroFactorAndPartialResults() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        let first = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(4), .operatorSymbol("-"), power(2)], cursor: Cursor()))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let points = first.intersections(with: zero, in: .defaultViewport).sorted { $0.x < $1.x }
        XCTAssertEqual(points.map(\.x), [-1, 0, 1])
        let shifted = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(16), .operatorSymbol("-"), power(14), .operatorSymbol("+"), .number("2")], cursor: Cursor()))
        let two = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()))
        let shiftedViewport = GraphViewport(xMin: -2, xMax: 2, yMin: 1, yMax: 3)
        let shiftedPoints = shifted.intersections(with: two, in: shiftedViewport).sorted { $0.x < $1.x }
        XCTAssertEqual(shiftedPoints.map(\.x), [-1, 0, 1])
        XCTAssertTrue(shiftedPoints.allSatisfy { $0.y == 2 })
        let partial = try PolynomialGraph(snapshot: EditorSnapshot(expression: [power(5), .operatorSymbol("+"), power(2)], cursor: Cursor()))
        XCTAssertEqual(partial.intersections(with: zero, in: .defaultViewport).map(\.x).sorted(), [-1, 0])
        XCTAssertTrue(first.intersections(with: first, in: .defaultViewport).isEmpty)
    }
    func testRationalHigherTermsCancelExactly() throws {
        let x = FormulaNode.variable("x")
        let cubic = FormulaNode.power([x], [.number("3")])
        let square = FormulaNode.power([x], [.number("2")])
        let oneThird = FormulaNode.fraction([.number("1")], [.number("3")])
        let twoSixths = FormulaNode.fraction([.number("2")], [.number("6")])
        let first = try PolynomialGraph(snapshot: EditorSnapshot(expression: [oneThird, cubic, .operatorSymbol("+"), square], cursor: Cursor()))
        let second = try PolynomialGraph(snapshot: EditorSnapshot(expression: [twoSixths, cubic, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        let points = first.intersections(with: second, in: .defaultViewport).sorted { $0.x < $1.x }
        XCTAssertEqual(points.count, 2)
        if points.count == 2 {
            XCTAssertEqual(points[0].x, -1, accuracy: 1e-12)
            XCTAssertEqual(points[0].y, 2.0 / 3.0, accuracy: 1e-12)
            XCTAssertEqual(points[1].x, 1, accuracy: 1e-12)
            XCTAssertEqual(points[1].y, 4.0 / 3.0, accuracy: 1e-12)
        }
    }
    func testTwoUserPolynomialsIntersectAndSwitchComparison() throws {
        let x = FormulaNode.variable("x")
        let first = try PolynomialGraph(snapshot: EditorSnapshot(expression: [x], cursor: Cursor()))
        let second = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")], cursor: Cursor()))
        let points = first.intersections(with: second, in: .defaultViewport)
        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points.first?.x, 1)
        XCTAssertEqual(points.first?.y, 1)
        var model = GraphModel(editorPolynomial: first, showingEditorPolynomial: true)
        model.historyComparison = second
        model.showingHistoryComparison = true
        XCTAssertEqual(model.comparisonIntersections, points)
        model.showingHistoryComparison = false
        XCTAssertTrue(model.comparisonIntersections.isEmpty)
    }
    func testQuadraticComparisonIntersectionsAndVisibility() throws {
        func constant(_ text: String) throws -> PolynomialGraph {
            try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number(text)], cursor: Cursor()))
        }
        let graph = try constant("1")
        let viewport = GraphViewport(xMin: -2, xMax: 2, yMin: 0.5, yMax: 2)
        let points = graph.intersectionsWithReferenceQuadratic(in: viewport).sorted { $0.x < $1.x }
        XCTAssertEqual(points.count, 2)
        if points.count == 2 {
            XCTAssertEqual(points[0].x, -sqrt(2), accuracy: 1e-12)
            XCTAssertEqual(points[1].x, sqrt(2), accuracy: 1e-12)
            XCTAssertEqual(points[0].y, 1, accuracy: 1e-12)
        }
        let clipped = GraphViewport(xMin: 0, xMax: 2, yMin: 0.5, yMax: 2)
        XCTAssertEqual(graph.intersectionsWithReferenceQuadratic(in: clipped).count, 1)
        XCTAssertTrue(graph.intersectionsWithReferenceQuadratic(in: GraphViewport(xMin: -2, xMax: 2, yMin: -2, yMax: 0)).isEmpty)
        var model = GraphModel(editorPolynomial: graph, showingEditorPolynomial: true)
        XCTAssertTrue(model.comparisonIntersections.isEmpty)
        model.showingQuadraticComparison = true
        XCTAssertEqual(model.comparisonIntersections.count, 2)
        model.showingEditorPolynomial = false
        XCTAssertTrue(model.comparisonIntersections.isEmpty)
    }
    func testQuadraticComparisonTangencyCoincidenceAndHigherDegree() throws {
        let x = FormulaNode.variable("x")
        let tangent = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), .number("1")], cursor: Cursor()))
        let tangentPoints = tangent.intersectionsWithReferenceQuadratic(in: .defaultViewport)
        XCTAssertEqual(tangentPoints.count, 1)
        XCTAssertEqual(tangentPoints.first?.x, 0)
        XCTAssertEqual(tangentPoints.first?.y, -1)
        let same = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.power([x], [.number("2")]), .operatorSymbol("-"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(same.intersectionsWithReferenceQuadratic(in: .defaultViewport).isEmpty)
        let cubic = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.power([x], [.number("3")])], cursor: Cursor()))
        XCTAssertTrue(cubic.intersectionsWithReferenceQuadratic(in: .defaultViewport).isEmpty)
    }
    func testYAxisInterceptForPolynomialAndViewport() throws {
        let x = FormulaNode.variable("x")
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.power([x], [.number("5")]), .operatorSymbol("-"), .fraction([.number("1")], [.number("2")])], cursor: Cursor()))
        XCTAssertEqual(graph.yIntercept(in: .defaultViewport), -0.5)
        XCTAssertNil(graph.yIntercept(in: GraphViewport(xMin: 1, xMax: 2, yMin: -1, yMax: 1)))
        XCTAssertNil(graph.yIntercept(in: GraphViewport(xMin: -1, xMax: 1, yMin: 0, yMax: 2)))
        let constant = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()))
        XCTAssertEqual(constant.yIntercept(in: .defaultViewport), 2)
        var model = GraphModel(editorPolynomial: graph, showingEditorPolynomial: true)
        XCTAssertEqual(model.editorYIntercept, -0.5)
        model.showingEditorPolynomial = false
        XCTAssertNil(model.editorYIntercept)
    }
    func testQuadraticFeaturesAndViewportClipping() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("1")], cursor: Cursor())
        let graph = try PolynomialGraph(snapshot: snapshot)
        let features = graph.features(in: .defaultViewport)
        XCTAssertEqual(Set(features.filter { $0.kind == .root }.map(\.x)), Set([-1, 1]))
        let vertex = try XCTUnwrap(features.first { $0.kind == .minimum })
        XCTAssertEqual(vertex.x, 0, accuracy: 1e-12)
        XCTAssertEqual(vertex.y, -1, accuracy: 1e-12)
        let clipped = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(graph.features(in: clipped).map(\.x), [1])
    }
    func testRepeatedNoRealAndLinearRoots() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let repeated = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertEqual(repeated.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x), [1])
        let noRoots = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(noRoots.features(in: .defaultViewport).filter { $0.kind == .root }.isEmpty)
        let line = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("2"), x, .operatorSymbol("-"), .number("1")], cursor: Cursor()))
        XCTAssertEqual(line.features(in: .defaultViewport).map(\.x), [0.5])
    }
    func testFactoredQuadraticsAgainstKnownRootsAndVertex() throws {
        let viewport = GraphViewport(xMin: -10, xMax: 10, yMin: -100, yMax: 100)
        func factor(_ root: Int) -> FormulaNode {
            .paren([.variable("x"), .operatorSymbol(root < 0 ? "+" : "-"), .number(String(abs(root)))], close: .real)
        }
        for r in -9...9 {
            for s in -9...9 {
                let snapshot = EditorSnapshot(expression: [factor(r), factor(s)], cursor: Cursor())
                let graph = try PolynomialGraph(snapshot: snapshot)
                let features = graph.features(in: viewport)
                let roots = features.filter { $0.kind == .root }.map(\.x).sorted()
                let expected = r == s ? [Double(r)] : [Double(min(r, s)), Double(max(r, s))]
                XCTAssertEqual(roots.count, expected.count, "roots \(r), \(s)")
                for (actual, reference) in zip(roots, expected) { XCTAssertEqual(actual, reference, accuracy: 1e-10) }
                let vertex = try XCTUnwrap(features.first { $0.kind == .minimum })
                XCTAssertEqual(vertex.x, Double(r + s) / 2, accuracy: 1e-10)
                XCTAssertEqual(vertex.y, -Double((r - s) * (r - s)) / 4, accuracy: 1e-10)
            }
        }
    }
    func testDownwardVertexAndConstantDegeneracy() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let downward = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.operatorSymbol("-"), square, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        let features = downward.features(in: .defaultViewport)
        XCTAssertEqual(Set(features.filter { $0.kind == .root }.map(\.x)), Set([-1, 1]))
        let vertex = try XCTUnwrap(features.first { $0.kind == .maximum })
        XCTAssertEqual(vertex.x, 0, accuracy: 1e-12)
        XCTAssertEqual(vertex.y, 1, accuracy: 1e-12)
        let constant = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        XCTAssertTrue(constant.features(in: .defaultViewport).isEmpty)
    }
    func testNearRepeatedRootsUseExactDiscriminantSign() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        func graph(_ constant: String) throws -> PolynomialGraph {
            try PolynomialGraph(snapshot: EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number(constant)], cursor: Cursor()))
        }
        let noRoots = try graph("1.000000000000000001")
        XCTAssertTrue(noRoots.features(in: .defaultViewport).filter { $0.kind == .root }.isEmpty)
        let twoRoots = try graph("0.999999999999999999")
        let roots = twoRoots.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x).sorted()
        XCTAssertEqual(roots.count, 2)
        if roots.count == 2 {
            XCTAssertEqual(roots[0], 1 - 1e-9, accuracy: 1e-12)
            XCTAssertEqual(roots[1], 1 + 1e-9, accuracy: 1e-12)
        }
    }
    func testDiscriminantOverflowDoesNotAssertRoots() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let nodes: [FormulaNode] = [.number("4000000000"), square, .operatorSymbol("+"), .number("4000000000"), x, .operatorSymbol("+"), .number("1")]
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        let viewport = GraphViewport(xMin: -2, xMax: 2, yMin: -5e9, yMax: 5e9)
        XCTAssertTrue(graph.features(in: viewport).filter { $0.kind == .root }.isEmpty)
    }
    func testGraphModelUsesEditorPolynomialAndCanReturnToExamples() throws {
        let nodes: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let polynomial = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        var model = GraphModel(selectedFunction: .reciprocal, editorPolynomial: polynomial, showingEditorPolynomial: true)
        XCTAssertEqual(model.evaluate(at: 0), -1)
        XCTAssertEqual(model.continuousPlotDomains, [-2.0...2.0])
        XCTAssertTrue(model.diagnosticSummary.contains("editor-polynomial"))
        XCTAssertEqual(model.editorFeatures.filter { $0.kind == .root }.count, 2)
        model.viewport = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(model.editorFeatures.filter { $0.kind == .root }.map(\.x), [1])
        model.showingEditorPolynomial = false
        XCTAssertTrue(model.editorFeatures.isEmpty)
        model.viewport = .defaultViewport
        XCTAssertTrue(model.evaluate(at: 0).isNaN)
        XCTAssertEqual(model.continuousPlotDomains.count, 2)
    }
    func testRejectsNonPolynomialAndIncompleteInput() {
        for nodes: [FormulaNode] in [
            [.fraction([.number("1")], [.variable("x")])],
            [.variable("x"), .operatorSymbol("+")],
            [.variable("y")],
            [.power([.variable("x")], [.number("17")])]
        ] {
            XCTAssertThrowsError(try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
    }
}
