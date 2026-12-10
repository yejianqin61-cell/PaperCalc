import Foundation
import MathEditorCore

/// A bounded polynomial compiled from the editor's exact expression semantics.
public struct PolynomialGraph: Equatable, Sendable {
    public let exactCoefficients: [String]
    private let coefficients: [Double]

    public init(snapshot: EditorSnapshot) throws {
        var exact = try PolynomialIntegral.coefficients(for: snapshot)
        // Parse the complete expression before removing cancelled high terms.
        while exact.count > 1 && exact.last == "0" { exact.removeLast() }
        try self.init(validatedExact: exact)
    }

    private init(validatedExact exact: [String]) throws {
        let values = try exact.map { coefficient -> Double in
            let parts = coefficient.split(separator: "/", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), let numerator = Double(parts[0]) else {
                throw ExactCalculation.Failure.unsupported
            }
            let denominator: Double
            if parts.count == 2 {
                guard let parsed = Double(parts[1]), parsed != 0 else { throw ExactCalculation.Failure.unsupported }
                denominator = parsed
            } else { denominator = 1 }
            let value = numerator / denominator
            guard value.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return value
        }
        self.exactCoefficients = exact
        self.coefficients = values
    }

    private init(exactCoefficients: [String], coefficients: [Double]) {
        self.exactCoefficients = exactCoefficients
        self.coefficients = coefficients
    }

    public var hasHighDegree: Bool {
        (exactCoefficients.lastIndex(where: { $0 != "0" }) ?? 0) > 2
    }

    /// The y-axis intersection, when it lies inside the visible viewport.
    public func yIntercept(in viewport: GraphViewport) -> Double? {
        guard viewport.isValid, viewport.xMin <= 0, viewport.xMax >= 0,
              let y = value(at: 0), y >= viewport.yMin, y <= viewport.yMax else { return nil }
        return y
    }

    /// Returns nil when the input or computed point cannot be represented finitely.
    public func value(at x: Double) -> Double? {
        guard x.isFinite else { return nil }
        var result = 0.0
        for coefficient in coefficients.reversed() {
            result = result * x + coefficient
            guard result.isFinite else { return nil }
        }
        return result
    }
}

public struct PolynomialGraphFeature: Equatable, Sendable {
    public enum Kind: String, Sendable { case root, minimum, maximum }
    public let kind: Kind
    public let x: Double
    public let y: Double
}

extension PolynomialGraph {
    /// Factor a cubic only when the candidate root and remainder are exact.
    private func cubicFactorRoots(in viewport: GraphViewport) -> [PolynomialGraphFeature] {
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        }
        func calculate(_ left: String, _ op: String, _ right: String) throws -> String {
            try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(op), operand(right)], cursor: Cursor()))
        }
        let a = exactCoefficients[3]
        var candidates: [String] = []
        if let centered = try? calculate(calculate("0", "-", exactCoefficients[2]), "/", calculate("3", "*", a)), centered != "0" {
            candidates.append(centered)
        }
        func addCandidate(_ text: String, _ x: Double) {
            guard let residual = value(at: x) else { return }
            var scale = 0.0
            for coefficient in coefficients.reversed() { scale = scale * abs(x) + abs(coefficient) }
            // Compare with the polynomial's own magnitude: a fixed absolute
            // floor would admit almost every candidate for tiny coefficients.
            if scale.isFinite && abs(residual) <= scale * 1e-12 { candidates.append(text) }
        }
        for integer in -100...100 where integer != 0 {
            addCandidate(String(integer), Double(integer))
        }
        for denominator in 2...10 {
            for numerator in -10...10 where numerator != 0 {
                var a = abs(numerator), b = denominator
                while b != 0 { (a, b) = (b, a % b) }
                if a == 1 { addCandidate("\(numerator)/\(denominator)", Double(numerator) / Double(denominator)) }
            }
        }
        for root in candidates {
            do {
                let b = try calculate(exactCoefficients[2], "+", calculate(a, "*", root))
                let c = try calculate(exactCoefficients[1], "+", calculate(b, "*", root))
                guard try calculate(exactCoefficients[0], "+", calculate(c, "*", root)) == "0" else { continue }
                // Multiplying a polynomial by a nonzero constant preserves its
                // roots. Normalize exactly before computing the discriminant
                // to avoid squaring a shared, very large denominator.
                let normalized = (try? [c, b, a].map { try calculate($0, "/", a) }) ?? [c, b, a]
                let reduced = try PolynomialGraph(validatedExact: normalized)
                var roots = reduced.features(in: viewport).filter { feature in
                    guard feature.kind == .root, let residual = value(at: feature.x) else { return false }
                    var scale = 0.0
                    for coefficient in coefficients.reversed() { scale = scale * abs(feature.x) + abs(coefficient) }
                    return scale.isFinite && abs(residual) <= max(scale, 1) * 1e-12
                }
                let parts = root.split(separator: "/")
                if let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1.0 {
                    let x = numerator / denominator
                    if x.isFinite, x >= viewport.xMin, x <= viewport.xMax, viewport.yMin <= 0, viewport.yMax >= 0,
                       !roots.contains(where: { $0.x == x }) { roots.append(.init(kind: .root, x: x, y: 0)) }
                }
                return roots
            } catch { continue }
        }
        return []
    }

    /// Verify features at the candidate from the highest two coefficients.
    private func shiftedCandidateFeatures(degree: Int, in viewport: GraphViewport) -> [PolynomialGraphFeature] {
        guard degree >= 3 else { return [] }
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        }
        func calculate(_ left: String, _ op: String, _ right: String) throws -> String {
            try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(op), operand(right)], cursor: Cursor()))
        }
        func double(_ value: String) -> Double? {
            let parts = value.split(separator: "/")
            guard let n = Double(parts[0]), let d = parts.count == 2 ? Double(parts[1]) : 1, d != 0 else { return nil }
            let result = n / d
            return result.isFinite ? result : nil
        }
        do {
            let candidate = try calculate(calculate("0", "-", exactCoefficients[degree - 1]), "/", calculate(String(degree), "*", exactCoefficients[degree]))
            guard candidate != "0", let x = double(candidate), x >= viewport.xMin, x <= viewport.xMax else { return [] }
            var order = Array(exactCoefficients.prefix(degree + 1))
            var extremum: PolynomialGraphFeature.Kind?
            for level in 1...degree {
                var next: [String] = []
                for index in 1..<order.count { next.append(try calculate(order[index], "*", String(index))) }
                order = next
                var value = "0"
                for coefficient in order.reversed() { value = try calculate(calculate(value, "*", candidate), "+", coefficient) }
                if value != "0" {
                    if level.isMultiple(of: 2) { extremum = value.hasPrefix("-") ? .maximum : .minimum }
                    break
                }
            }
            var exactY = "0"
            for coefficient in exactCoefficients.prefix(degree + 1).reversed() {
                exactY = try calculate(calculate(exactY, "*", candidate), "+", coefficient)
            }
            guard let y = double(exactY), y >= viewport.yMin, y <= viewport.yMax else { return [] }
            var features: [PolynomialGraphFeature] = []
            if let extremum { features.append(.init(kind: extremum, x: x, y: y)) }
            if exactY == "0" { features.append(.init(kind: .root, x: x, y: 0)) }
            return features
        } catch { return [] }
    }

    private func polynomialExtrema(degree: Int, in viewport: GraphViewport) -> [PolynomialGraphFeature] {
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        }
        var derivative: [String] = []
        for index in 1...degree {
            let expression: [FormulaNode] = [operand(exactCoefficients[index]), .operatorSymbol("*"), .number(String(index))]
            guard let value = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())) else { return [] }
            derivative.append(value)
        }
        guard let graph = try? PolynomialGraph(validatedExact: derivative) else { return [] }
        let rootViewport = GraphViewport(xMin: viewport.xMin, xMax: viewport.xMax, yMin: -1, yMax: 1)
        let stationary = graph.features(in: rootViewport).filter { $0.kind == .root }
        var result: [PolynomialGraphFeature] = stationary.compactMap { root in
            guard let y = value(at: root.x), y >= viewport.yMin, y <= viewport.yMax else { return nil }
            if root.x == 0, derivative[0] == "0",
               let order = derivative.firstIndex(where: { $0 != "0" }), order >= 3, !order.isMultiple(of: 2) {
                return .init(kind: derivative[order].hasPrefix("-") ? .maximum : .minimum, x: 0, y: y)
            }
            var curvature = 0.0
            var scale = 0.0
            for index in stride(from: degree, through: 2, by: -1) {
                let term = coefficients[index] * Double(index * (index - 1))
                curvature = curvature * root.x + term
                scale = scale * abs(root.x) + abs(term)
            }
            guard curvature.isFinite, scale.isFinite, scale > 0, abs(curvature) > scale * 1e-12 else { return nil }
            return .init(kind: curvature > 0 ? .minimum : .maximum, x: root.x, y: y)
        }
        if viewport.yMin <= 0, viewport.yMax >= 0 {
            stationaryLoop: for root in stationary where root.x != 0 && root.x.isFinite && abs(root.x) <= 1_000_000 {
                var seen: Set<String> = []
                func verifyCandidate(_ numerator: Int64, _ denominator: Int64) -> Bool {
                    var a = abs(numerator), b = denominator
                    while b != 0 { (a, b) = (b, a % b) }
                    let divisor = max(a, 1)
                    let n = numerator / divisor, d = denominator / divisor
                    let text = "\(n)/\(d)"
                    let value = Double(n) / Double(d)
                    guard value >= viewport.xMin, value <= viewport.xMax, seen.insert(text).inserted else { return false }
                    var exactY = "0"
                    for coefficient in exactCoefficients.prefix(degree + 1).reversed() {
                        let expression: [FormulaNode] = [operand(exactY), .operatorSymbol("*"), operand(text), .operatorSymbol("+"), operand(coefficient)]
                        guard let next = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())) else { return false }
                        exactY = next
                    }
                    guard exactY == "0" else { return false }
                    if !result.contains(where: { $0.kind == .root && $0.x == value }) {
                        result.append(.init(kind: .root, x: value, y: 0))
                    }
                    // Correct a floating-point vertex only when the exact first and
                    // second derivatives independently prove a non-flat extremum.
                    func evaluate(_ coefficients: [String]) -> String? {
                        var total = "0"
                        for coefficient in coefficients.reversed() {
                            let expression: [FormulaNode] = [operand(total), .operatorSymbol("*"), operand(text), .operatorSymbol("+"), operand(coefficient)]
                            guard let next = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())) else { return nil }
                            total = next
                        }
                        return total
                    }
                    if evaluate(derivative) == "0" {
                        var second: [String] = []
                        for index in 1..<derivative.count {
                            let expression: [FormulaNode] = [operand(derivative[index]), .operatorSymbol("*"), .number(String(index))]
                            guard let coefficient = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())) else { return true }
                            second.append(coefficient)
                        }
                        if let curvature = evaluate(second), curvature != "0" {
                            let kind: PolynomialGraphFeature.Kind = curvature.hasPrefix("-") ? .maximum : .minimum
                            result.removeAll { ($0.kind == .minimum || $0.kind == .maximum) && $0.x == root.x }
                            if !result.contains(where: { $0.kind == kind && $0.x == value }) {
                                result.append(.init(kind: kind, x: value, y: 0))
                            }
                        }
                    }
                    return true
                }
                for power in 0...20 {
                    let denominator = Int64(1) << power
                    let numerator = root.x * Double(denominator)
                    if numerator.rounded(.towardZero) == numerator {
                        if verifyCandidate(Int64(numerator), denominator) { continue stationaryLoop }
                        break
                    }
                }
                for denominator in 1...1000 {
                    let scaled = root.x * Double(denominator)
                    let numerator = scaled.rounded()
                    if abs(numerator / Double(denominator) - root.x) <= 1e-10 {
                        if verifyCandidate(Int64(numerator), Int64(denominator)) { continue stationaryLoop }
                    }
                }
            }
        }
        if degree == 4 {
            // A quartic flat extremum must have f′ = f″ = f‴ = 0 at −c₃/(4c₄).
            func calculate(_ left: String, _ operation: String, _ right: String) throws -> String {
                try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(operation), operand(right)], cursor: Cursor()))
            }
            do {
                let candidate = try calculate(calculate("0", "-", exactCoefficients[3]), "/", calculate("4", "*", exactCoefficients[4]))
                if candidate != "0" {
                    var order = derivative
                    var verified = true
                    for level in 0..<3 {
                        var value = "0"
                        for coefficient in order.reversed() { value = try calculate(calculate(value, "*", candidate), "+", coefficient) }
                        if value != "0" { verified = false; break }
                        if level < 2 {
                            var next: [String] = []
                            for index in 1..<order.count { next.append(try calculate(order[index], "*", String(index))) }
                            order = next
                        }
                    }
                    let parts = candidate.split(separator: "/")
                    if verified, let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1.0 {
                        let x = numerator / denominator
                        var exactY = "0"
                        for coefficient in exactCoefficients.prefix(5).reversed() {
                            exactY = try calculate(calculate(exactY, "*", candidate), "+", coefficient)
                        }
                        let yParts = exactY.split(separator: "/")
                        if let yNumerator = Double(yParts[0]), let yDenominator = yParts.count == 2 ? Double(yParts[1]) : 1.0 {
                            let y = yNumerator / yDenominator
                            if x.isFinite, y.isFinite, x >= viewport.xMin, x <= viewport.xMax,
                               y >= viewport.yMin, y <= viewport.yMax {
                                let kind: PolynomialGraphFeature.Kind = exactCoefficients[4].hasPrefix("-") ? .maximum : .minimum
                                if !result.contains(where: { $0.kind == kind && $0.x == x }) {
                                    result.append(.init(kind: kind, x: x, y: y))
                                }
                                if exactY == "0", !result.contains(where: { $0.kind == .root && $0.x == x }) {
                                    result.append(.init(kind: .root, x: x, y: 0))
                                }
                            }
                        }
                    }
                }
            } catch {
                // Exact arithmetic limits mean the candidate cannot be verified.
            }
        }
        return result
    }

    /// Verified roots and low-degree vertices; high-degree results can be incomplete.
    public func features(in viewport: GraphViewport) -> [PolynomialGraphFeature] {
        guard viewport.isValid else { return [] }
        var degree = exactCoefficients.count - 1
        while degree > 0 && exactCoefficients[degree] == "0" { degree -= 1 }
        if degree > 2 {
            var zeros = 0
            while zeros < degree && exactCoefficients[zeros] == "0" { zeros += 1 }
            var roots: [PolynomialGraphFeature] = degree <= 4 ? polynomialExtrema(degree: degree, in: viewport) : []
            for feature in shiftedCandidateFeatures(degree: degree, in: viewport) {
                if let index = roots.firstIndex(where: { $0.kind == feature.kind && $0.x == feature.x }) {
                    roots[index] = feature
                } else {
                    roots.append(feature)
                }
            }
            if degree == 3 {
                for feature in cubicFactorRoots(in: viewport) where !roots.contains(where: { $0.kind == .root && $0.x == feature.x }) {
                    roots.append(feature)
                }
            }
            if degree > 4, viewport.xMin <= 0, viewport.xMax >= 0,
               let order = (1...degree).first(where: { exactCoefficients[$0] != "0" }),
               order >= 2, order.isMultiple(of: 2), let y = value(at: 0),
               y >= viewport.yMin, y <= viewport.yMax {
                roots.append(.init(kind: exactCoefficients[order].hasPrefix("-") ? .maximum : .minimum, x: 0, y: y))
            }
            guard zeros > 0 else { return roots }
            if viewport.xMin <= 0 && viewport.xMax >= 0 && viewport.yMin <= 0 && viewport.yMax >= 0,
               !roots.contains(where: { $0.kind == .root && $0.x == 0 }) {
                roots.append(.init(kind: .root, x: 0, y: 0))
            }
            let reduced = PolynomialGraph(exactCoefficients: Array(exactCoefficients[zeros...]), coefficients: Array(coefficients[zeros...]))
            for feature in reduced.features(in: viewport) where feature.kind == .root {
                guard let residual = value(at: feature.x) else { continue }
                var scale = 0.0
                for coefficient in coefficients.reversed() { scale = scale * abs(feature.x) + abs(coefficient) }
                guard scale.isFinite, abs(residual) <= max(scale, 1) * 1e-12,
                      !roots.contains(where: { $0.kind == .root && $0.x == feature.x }) else { continue }
                roots.append(feature)
            }
            return roots
        }
        guard degree == 1 || degree == 2 else { return [] }
        let c = coefficients[0], b = coefficients[1]
        func visible(_ x: Double, _ y: Double) -> Bool {
            x.isFinite && y.isFinite && x >= viewport.xMin && x <= viewport.xMax && y >= viewport.yMin && y <= viewport.yMax
        }
        func rootIsReliable(_ x: Double) -> Bool {
            guard let residual = value(at: x) else { return false }
            let scale = degree == 1 ? abs(b * x) + abs(c) : abs(coefficients[2] * x * x) + abs(b * x) + abs(c)
            return scale.isFinite && abs(residual) <= max(scale, 1) * 1e-12
        }
        var result: [PolynomialGraphFeature] = []
        func addRoot(_ x: Double) {
            guard visible(x, 0), rootIsReliable(x), !result.contains(where: { $0.kind == .root && $0.x == x }) else { return }
            result.append(.init(kind: .root, x: x, y: 0))
        }
        if degree == 1 {
            addRoot(-c / b)
            return result
        }
        let a = coefficients[2]
        let vertexX = -b / (2 * a)
        // Determine the discriminant using the exact rational evaluator; overflow means no root markers.
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        }
        let aa = operand(exactCoefficients[2]), bb = operand(exactCoefficients[1]), cc = operand(exactCoefficients[0])
        // At the vertex, y = c - b²/(4a). Exact evaluation avoids cancellation
        // moving a visible vertex across a viewport boundary.
        let vertexExpression: [FormulaNode] = [cc, .operatorSymbol("-"), .fraction([bb, .operatorSymbol("*"), bb], [.number("4"), .operatorSymbol("*"), aa])]
        let exactVertexY = (try? ExactCalculation.evaluate(EditorSnapshot(expression: vertexExpression, cursor: Cursor()))).flatMap { value -> Double? in
            let parts = value.split(separator: "/")
            guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1.0 else { return nil }
            let result = numerator / denominator
            return result.isFinite ? result : nil
        }
        if let vertexY = exactVertexY ?? value(at: vertexX), visible(vertexX, vertexY) {
            result.append(.init(kind: a > 0 ? .minimum : .maximum, x: vertexX, y: vertexY))
        }
        let expression: [FormulaNode] = [bb, .operatorSymbol("*"), bb, .operatorSymbol("-"), .number("4"), .operatorSymbol("*"), aa, .operatorSymbol("*"), cc]
        guard let exactD = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())), !exactD.hasPrefix("-") else { return result }
        if exactD == "0" { addRoot(vertexX); return result }
        let parts = exactD.split(separator: "/")
        guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1.0 else { return result }
        let d = numerator / denominator
        guard d > 0, d.isFinite else { return result }
        let q = -0.5 * (b + (b < 0 ? -sqrt(d) : sqrt(d)))
        guard q.isFinite, q != 0 else { return result }
        addRoot(q / a)
        addRoot(c / q)
        return result
    }
}

public struct PolynomialGraphIntersection: Equatable, Sendable {
    public let x: Double
    public let y: Double
}

extension PolynomialGraph {
    /// Verified intersections; high-degree results can be incomplete.
    public func intersections(with other: PolynomialGraph, in viewport: GraphViewport) -> [PolynomialGraphIntersection] {
        guard viewport.isValid else { return [] }
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let valueNode: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), valueNode] : [valueNode], close: .real)
        }
        var differenceCoefficients: [String] = []
        for degree in 0..<max(exactCoefficients.count, other.exactCoefficients.count) {
            let left = degree < exactCoefficients.count ? exactCoefficients[degree] : "0"
            let right = degree < other.exactCoefficients.count ? other.exactCoefficients[degree] : "0"
            let expression: [FormulaNode] = [operand(left), .operatorSymbol("-"), operand(right)]
            guard let difference = try? ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor())) else { return [] }
            differenceCoefficients.append(difference)
        }
        guard let graph = try? PolynomialGraph(validatedExact: differenceCoefficients) else { return [] }
        // Root visibility depends on x only; intersection y is checked against the original viewport below.
        let rootViewport = GraphViewport(xMin: viewport.xMin, xMax: viewport.xMax, yMin: -1, yMax: 1)
        return graph.features(in: rootViewport).filter { $0.kind == .root }.compactMap { root in
            guard let y = value(at: root.x), y >= viewport.yMin, y <= viewport.yMax else { return nil }
            guard let otherY = other.value(at: root.x) else { return nil }
            let scale = max(abs(y), abs(otherY), 1)
            guard scale.isFinite, abs(y - otherY) <= scale * 1e-12 else { return nil }
            return PolynomialGraphIntersection(x: root.x, y: y)
        }
    }

    public func intersectionsWithReferenceQuadratic(in viewport: GraphViewport) -> [PolynomialGraphIntersection] {
        let nodes: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        guard let demo = try? PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor())) else { return [] }
        return intersections(with: demo, in: viewport)
    }

}
