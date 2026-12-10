import Foundation
import MathEditorCore

/// A deliberately narrow, continuous editor function with explicit angle mode.
public struct TrigonometricGraph: Equatable, Sendable {
    private let name: String
    private let degrees: Bool
    private let argument: PolynomialGraph

    private static func boundedTangentCoefficient(_ text: String) -> Double? {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), let numerator = Int64(parts[0]),
              let denominator = parts.count == 2 ? Int64(parts[1]) : 1,
              (1...1000).contains(denominator) else { return nil }
        return Double(numerator) / Double(denominator)
    }

    public init?(snapshot: EditorSnapshot, degrees: Bool) {
        guard snapshot.expression.count == 1,
              case let .function(name, argument, close) = snapshot.expression[0],
              (name == "sin" || name == "cos" || name == "tan"), close == .real else { return nil }
        func closed(_ nodes: [FormulaNode]) -> Bool {
            nodes.allSatisfy { node in
                switch node {
                case .number, .variable, .operatorSymbol: return true
                case let .paren(body, close): return close == .real && closed(body)
                case let .fraction(top, bottom), let .power(top, bottom): return closed(top) && closed(bottom)
                default: return false
                }
            }
        }
        guard let polynomial = try? PolynomialGraph(snapshot: EditorSnapshot(expression: argument, cursor: Cursor())),
              closed(argument) else { return nil }
        if name == "tan" {
            guard (1...2).contains(polynomial.exactCoefficients.count),
                  let offset = Self.boundedTangentCoefficient(polynomial.exactCoefficients[0]), abs(offset) <= 1_000_000 else { return nil }
            if polynomial.exactCoefficients.count == 2 {
                guard let scale = Self.boundedTangentCoefficient(polynomial.exactCoefficients[1]),
                      abs(scale) >= 0.001, abs(scale) <= 1000 else { return nil }
            }
        }
        self.name = name
        self.degrees = degrees
        self.argument = polynomial
    }

    public func value(at x: Double) -> Double {
        guard let input = argument.value(at: x) else { return .nan }
        let angle = degrees ? input * (.pi / 180) : input
        if name == "tan" {
            guard abs(cos(angle)) > 1e-12 else { return .nan }
            return tan(angle)
        }
        return name == "sin" ? sin(angle) : cos(angle)
    }

    public var hasNonlinearArgument: Bool { argument.exactCoefficients.count > 2 }
    public var isTangent: Bool { name == "tan" }
    public var isUndefinedConstantTangent: Bool {
        isTangent && argument.exactCoefficients.count == 1 && !value(at: 0).isFinite
    }
    private var tangentScale: Double { Self.boundedTangentCoefficient(argument.exactCoefficients[1]) ?? 0 }
    private var tangentOffset: Double { Self.boundedTangentCoefficient(argument.exactCoefficients[0]) ?? 0 }

    /// Splits tan(x) around every visible pole; unsafe or dense ranges are omitted.
    public func plotDomains(in viewport: GraphViewport) -> [ClosedRange<Double>] {
        guard viewport.isValid else { return [] }
        guard isTangent else { return [viewport.xMin...viewport.xMax] }
        if argument.exactCoefficients.count == 1 {
            return value(at: 0).isFinite ? [viewport.xMin...viewport.xMax] : []
        }
        guard let first = argument.value(at: viewport.xMin), let last = argument.value(at: viewport.xMax) else { return [] }
        let scale = tangentScale
        let halfPeriod = degrees ? 90.0 : Double.pi / 2
        let period = halfPeriod * 2
        let lowerIndex = floor((min(first, last) - halfPeriod) / period) - 1
        let upperIndex = ceil((max(first, last) - halfPeriod) / period) + 1
        guard lowerIndex.isFinite, upperIndex.isFinite, lowerIndex >= -1_000_000,
              upperIndex <= 1_000_000, upperIndex >= lowerIndex, upperIndex - lowerIndex <= 64 else { return [] }
        var start = viewport.xMin
        var domains: [ClosedRange<Double>] = []
        let poles = (Int(lowerIndex)...Int(upperIndex)).map { index -> (Double, Double) in
            let phase = halfPeriod + Double(index) * period
            return ((phase - tangentOffset) / scale, phase)
        }.sorted { $0.0 < $1.0 }
        for (pole, phase) in poles {
            let gap = max(viewport.xSpan * 1e-10, pole.ulp * 64, phase.ulp * 64 / abs(scale),
                          tangentOffset.ulp * 64 / abs(scale), abs(pole) * scale.ulp * 64 / abs(scale),
                          Double.leastNonzeroMagnitude)
            guard pole + gap >= viewport.xMin, pole - gap <= viewport.xMax else { continue }
            let end = min(viewport.xMax, pole - gap)
            if start < end { domains.append(start...end) }
            start = max(start, pole + gap)
        }
        if start < viewport.xMax { domains.append(start...viewport.xMax) }
        return domains
    }

    /// Finds a bounded subset of crossings; tangencies and dense crossings may be missed.
    public func intersections(with other: PolynomialGraph, in viewport: GraphViewport) -> [PolynomialGraphIntersection] {
        guard viewport.isValid, viewport.xSpan <= 10_000 else { return [] }
        if !isTangent, argument.exactCoefficients.count == 2, other.exactCoefficients.count == 1,
           ["-1", "0", "1"].contains(other.exactCoefficients[0]), let level = other.value(at: 0) {
            let candidates = features(in: viewport)
            if !candidates.isEmpty {
                return candidates.filter { $0.y == level }.prefix(32).map {
                    PolynomialGraphIntersection(x: $0.x, y: $0.y)
                }
            }
        }
        func difference(_ x: Double) -> Double {
            guard let otherValue = other.value(at: x) else { return .nan }
            return value(at: x) - otherValue
        }
        let domains = isTangent ? plotDomains(in: viewport) : [viewport.xMin...viewport.xMax]
        guard !domains.isEmpty, domains.count <= 16 else { return [] }
        let samples = max(8, 256 / domains.count)
        var result: [PolynomialGraphIntersection] = []
        domainLoop: for domain in domains {
            var previous: (Double, Double)?
            for index in 0...samples {
                let x = domain.lowerBound + (domain.upperBound - domain.lowerBound) * Double(index) / Double(samples)
                let y = difference(x)
                guard x.isFinite, y.isFinite else { previous = nil; continue }
                if y == 0 {
                    // Preserve an exact sampled intersection, including a
                    // tangency, without treating coincident curves as points.
                    if index > 0, index < samples {
                        let nextX = domain.lowerBound + (domain.upperBound - domain.lowerBound) * Double(index + 1) / Double(samples)
                        let nextY = difference(nextX)
                        if let (lastX, lastY) = previous, lastX < x, nextX > x,
                           lastY != 0, nextY.isFinite, nextY != 0,
                           let otherValue = other.value(at: x),
                           otherValue >= viewport.yMin, otherValue <= viewport.yMax {
                            result.append(PolynomialGraphIntersection(x: x, y: otherValue))
                            if result.count == 32 { break domainLoop }
                        }
                    }
                    previous = nil
                    continue
                }
                if let (lastX, lastY) = previous, x > lastX, lastY.sign != y.sign {
                    let tolerance = max(viewport.xSpan * 1e-10, 1e-12)
                    if case let .root(root, _) = BracketedRootSolver.solve(lower: lastX, upper: x,
                        intervalTolerance: tolerance, residualTolerance: 1e-9, function: difference),
                       let otherValue = other.value(at: root),
                       otherValue >= viewport.yMin, otherValue <= viewport.yMax,
                       abs(value(at: root) - otherValue) <= 1e-9,
                       result.last.map({ abs($0.x - root) > tolerance }) ?? true {
                        result.append(PolynomialGraphIntersection(x: root, y: otherValue))
                        if result.count == 32 { break domainLoop }
                    }
                }
                previous = (x, y)
            }
        }
        // A sign-change search has no sample outside the viewport, so verify
        // exact endpoint matches separately and exclude coincident curves.
        for (endpoint, inward) in [(viewport.xMin, true), (viewport.xMax, false)] {
            guard let domain = domains.first(where: { $0.contains(endpoint) }),
                  difference(endpoint) == 0,
                  let y = other.value(at: endpoint), y >= viewport.yMin, y <= viewport.yMax else { continue }
            let step = (domain.upperBound - domain.lowerBound) / Double(samples)
            let neighbor = inward ? endpoint + step : endpoint - step
            let neighborDifference = difference(neighbor)
            guard neighbor != endpoint, domain.contains(neighbor), neighborDifference.isFinite,
                  neighborDifference != 0 else { continue }
            result.append(PolynomialGraphIntersection(x: endpoint, y: y))
        }
        if (hasNonlinearArgument || isTangent), other.exactCoefficients.count == 1,
           ["0", "1"].contains(other.exactCoefficients[0]), let level = other.value(at: 0) {
            result.append(contentsOf: features(in: viewport).filter { $0.y == level }.map {
                PolynomialGraphIntersection(x: $0.x, y: level)
            })
        }
        let tolerance = max(viewport.xSpan * 1e-10, 1e-12)
        var unique: [PolynomialGraphIntersection] = []
        for point in result.sorted(by: { $0.x < $1.x }) {
            if unique.last.map({ abs($0.x - point.x) <= tolerance }) == true { continue }
            unique.append(point)
            if unique.count == 32 { break }
        }
        return unique
    }

    /// Bounded approximate features; dense or numerically unsafe ranges are omitted.
    public func features(in viewport: GraphViewport) -> [PolynomialGraphFeature] {
        guard viewport.isValid else { return [] }
        if isTangent {
            guard argument.exactCoefficients.count == 2 else { return [] }
            guard viewport.yMin <= 0, viewport.yMax >= 0, !plotDomains(in: viewport).isEmpty else { return [] }
            guard let first = argument.value(at: viewport.xMin), let last = argument.value(at: viewport.xMax) else { return [] }
            let period = degrees ? 180.0 : Double.pi
            let low = ceil(min(first, last) / period) - 1
            let high = floor(max(first, last) / period) + 1
            guard low.isFinite, high.isFinite, low >= -1_000_000, high <= 1_000_000,
                  high >= low, high - low <= 64 else { return [] }
            return (Int(low)...Int(high)).compactMap { index in
                let x = (Double(index) * period - tangentOffset) / tangentScale
                guard x >= viewport.xMin, x <= viewport.xMax, abs(value(at: x)) <= 1e-9 else { return nil }
                return PolynomialGraphFeature(kind: .root, x: x, y: 0)
            }.sorted { $0.x < $1.x }
        }
        if hasNonlinearArgument {
            let target = name == "sin" ? 0.0 : 1.0
            let searchViewport = GraphViewport(xMin: viewport.xMin, xMax: viewport.xMax,
                                               yMin: -Double.greatestFiniteMagnitude / 4,
                                               yMax: Double.greatestFiniteMagnitude / 4)
            let argumentFeatures = argument.features(in: searchViewport)
            var result = argumentFeatures.filter {
                $0.kind == .root && target >= viewport.yMin && target <= viewport.yMax && abs(value(at: $0.x) - target) <= 1e-10
            }.map { PolynomialGraphFeature(kind: name == "sin" ? .root : .maximum, x: $0.x, y: target) }
            if argument.exactCoefficients.count == 3 {
                for feature in argumentFeatures where feature.kind != .root {
                    let x = feature.x
                    let y = value(at: x)
                    let angle = degrees ? feature.y * (.pi / 180) : feature.y
                    let derivative = name == "sin" ? cos(angle) : -sin(angle)
                    let step = max(x.ulp * 16, min(viewport.xSpan * 1e-5, 1e-3))
                    let left = value(at: x - step), right = value(at: x + step)
                    guard y.isFinite, derivative.isFinite, abs(derivative) > 1e-8,
                          y >= viewport.yMin, y <= viewport.yMax,
                          left.isFinite, right.isFinite else { continue }
                    let kind: PolynomialGraphFeature.Kind = (feature.kind == .minimum) == (derivative > 0) ? .minimum : .maximum
                    guard !result.contains(where: { $0.kind == kind && abs($0.x - x) <= max(viewport.xSpan * 1e-12, 1e-12) }) else { continue }
                    guard kind == .minimum ? (y < left && y < right) : (y > left && y > right) else { continue }
                    result.append(PolynomialGraphFeature(kind: kind, x: x, y: y))
                }
            }
            return result.sorted { $0.x < $1.x }
        }
        guard argument.exactCoefficients.count == 2,
              let first = argument.value(at: viewport.xMin),
              let last = argument.value(at: viewport.xMax) else { return [] }
        func coefficient(_ text: String) -> Double? {
            let parts = text.split(separator: "/")
            guard let numerator = Double(parts[0]) else { return nil }
            guard parts.count == 2 else { return numerator }
            guard let denominator = Double(parts[1]), denominator != 0 else { return nil }
            return numerator / denominator
        }
        guard let offset = coefficient(argument.exactCoefficients[0]),
              let slope = coefficient(argument.exactCoefficients[1]), slope.isFinite, slope != 0 else { return [] }
        let quarter = degrees ? 90.0 : Double.pi / 2
        let low = floor(min(first, last) / quarter) - 1
        let high = ceil(max(first, last) / quarter) + 1
        guard low.isFinite, high.isFinite, low >= -1_000_000, high <= 1_000_000,
              high >= low, high - low <= 128 else { return [] }
        var result: [PolynomialGraphFeature] = []
        for k in Int(low)...Int(high) {
            let x = (Double(k) * quarter - offset) / slope
            let phase = (k % 4 + 4) % 4
            let y: Double = name == "sin" ? [0, 1, 0, -1][phase] : [1, 0, -1, 0][phase]
            guard x.isFinite, x >= viewport.xMin, x <= viewport.xMax,
                  y >= viewport.yMin, y <= viewport.yMax,
                  abs(value(at: x) - y) <= 1e-10 else { continue }
            result.append(PolynomialGraphFeature(kind: y == 0 ? .root : y > 0 ? .maximum : .minimum, x: x, y: y))
        }
        return result.sorted { $0.x < $1.x }
    }
}

public enum ReferenceCurve: String, CaseIterable, Equatable, Sendable, Identifiable {
    case quadratic = "quadratic"
    case reciprocal = "reciprocal"

    public var id: String { rawValue }

    public var displayFormula: String {
        switch self {
        case .quadratic:
            return "y = x² − 1"
        case .reciprocal:
            return "y = 1/x"
        }
    }

    public var subtitle: String {
        switch self {
        case .quadratic:
            return "固定函数验证 · 过 (−1, 0)、(0, −1)、(1, 0)"
        case .reciprocal:
            return "间断点验证 · x = 0 处无定义并自动断线"
        }
    }

    public func value(at x: Double) -> Double {
        switch self {
        case .quadratic:
            return x * x - 1.0
        case .reciprocal:
            guard x != 0.0 else { return .nan }
            return 1.0 / x
        }
    }
}

public struct GraphViewport: Equatable, Sendable {
    public var xMin: Double
    public var xMax: Double
    public var yMin: Double
    public var yMax: Double

    public static let defaultViewport = GraphViewport(
        xMin: -2.0,
        xMax: 2.0,
        yMin: -3.2,
        yMax: 3.2
    )

    public init(xMin: Double, xMax: Double, yMin: Double, yMax: Double) {
        self.xMin = xMin
        self.xMax = xMax
        self.yMin = yMin
        self.yMax = yMax
    }

    public var xDomain: ClosedRange<Double> { xMin...xMax }
    public var yDomain: ClosedRange<Double> { yMin...yMax }
    public var xSpan: Double { xMax - xMin }
    public var ySpan: Double { yMax - yMin }
    public var isValid: Bool {
        xMin.isFinite && xMax.isFinite && yMin.isFinite && yMax.isFinite &&
        xMin < xMax && yMin < yMax && xSpan.isFinite && ySpan.isFinite
    }

    public var formattedSummary: String {
        String(
            format: "x: [%.2f, %.2f]   y: [%.2f, %.2f]",
            locale: Locale(identifier: "en_US_POSIX"),
            xMin,
            xMax,
            yMin,
            yMax
        )
    }
}

public struct GraphFeatureAnnotation: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let kinds: [PolynomialGraphFeature.Kind]

    public var label: String {
        kinds.map { kind in
            switch kind {
            case .root: return "根"
            case .minimum: return "极小"
            case .maximum: return "极大"
            }
        }.joined(separator: "、")
    }
}

public struct GraphModel: Equatable, Sendable {
    public var selectedFunction: ReferenceCurve
    public var viewport: GraphViewport
    public var editorPolynomial: PolynomialGraph?
    public var editorTrigonometric: TrigonometricGraph?
    public var showingEditorPolynomial: Bool
    public var showingQuadraticComparison = false
    public var historyComparison: PolynomialGraph?
    public var showingHistoryComparison = false

    public init(
        selectedFunction: ReferenceCurve = .quadratic,
        viewport: GraphViewport = .defaultViewport,
        editorPolynomial: PolynomialGraph? = nil,
        showingEditorPolynomial: Bool = false,
        editorTrigonometric: TrigonometricGraph? = nil
    ) {
        self.selectedFunction = selectedFunction
        self.viewport = viewport
        self.editorPolynomial = editorPolynomial
        self.editorTrigonometric = editorTrigonometric
        self.showingEditorPolynomial = showingEditorPolynomial && (editorPolynomial != nil || editorTrigonometric != nil)
    }

    public var comparisonIntersections: [PolynomialGraphIntersection] {
        guard showingEditorPolynomial else { return [] }
        if editorPolynomial == nil, let editorTrigonometric {
            if showingHistoryComparison, let historyComparison {
                return editorTrigonometric.intersections(with: historyComparison, in: viewport)
            }
            if showingQuadraticComparison {
                let nodes: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
                guard let reference = try? PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor())) else { return [] }
                return editorTrigonometric.intersections(with: reference, in: viewport)
            }
            return []
        }
        guard let editorPolynomial else { return [] }
        if showingHistoryComparison, let historyComparison {
            return editorPolynomial.intersections(with: historyComparison, in: viewport)
        }
        if showingQuadraticComparison { return editorPolynomial.intersectionsWithReferenceQuadratic(in: viewport) }
        return []
    }

    public var editorYIntercept: Double? {
        guard showingEditorPolynomial, viewport.isValid else { return nil }
        if let editorPolynomial { return editorPolynomial.yIntercept(in: viewport) }
        guard viewport.xMin <= 0, viewport.xMax >= 0, let editorTrigonometric else { return nil }
        let value = editorTrigonometric.value(at: 0)
        guard value.isFinite, value >= viewport.yMin, value <= viewport.yMax else { return nil }
        return value
    }

    public var editorFeatures: [PolynomialGraphFeature] {
        guard showingEditorPolynomial else { return [] }
        if let editorPolynomial { return editorPolynomial.features(in: viewport) }
        return editorTrigonometric?.features(in: viewport) ?? []
    }

    /// Combine only exactly coincident points, retaining each feature type.
    public var editorFeatureAnnotations: [GraphFeatureAnnotation] {
        var groups: [GraphFeatureAnnotation] = []
        for feature in editorFeatures {
            if let index = groups.firstIndex(where: { $0.x == feature.x && $0.y == feature.y }) {
                let current = groups[index]
                guard !current.kinds.contains(feature.kind) else { continue }
                groups[index] = GraphFeatureAnnotation(x: current.x, y: current.y, kinds: current.kinds + [feature.kind])
            } else {
                groups.append(GraphFeatureAnnotation(x: feature.x, y: feature.y, kinds: [feature.kind]))
            }
        }
        return groups
    }

    public func evaluate(at x: Double) -> Double {
        if showingEditorPolynomial { return editorPolynomial?.value(at: x) ?? editorTrigonometric?.value(at: x) ?? .nan }
        return selectedFunction.value(at: x)
    }

    /// Continuous sub-domains within `viewport.xDomain` passed to Swift Charts `LinePlot`.
    /// For `y = 1/x`, splits strictly around `x = 0` so neither endpoint touches the pole and
    /// two branches are never connected across the vertical asymptote regardless of pan/zoom.
    public var continuousPlotDomains: [ClosedRange<Double>] {
        let lower = viewport.xMin
        let upper = viewport.xMax
        guard viewport.isValid else { return [] }
        if showingEditorPolynomial {
            if editorPolynomial == nil, let editorTrigonometric { return editorTrigonometric.plotDomains(in: viewport) }
            return [lower...upper]
        }

        switch selectedFunction {
        case .quadratic:
            return [lower...upper]

        case .reciprocal:
            if upper < 0 || lower > 0 { return [lower...upper] }
            let yBound = max(abs(viewport.yMin), abs(viewport.yMax), 1.0)
            let poleHalfGap = max(
                Double.leastNonzeroMagnitude,
                min((1.0 / yBound) * 0.25, viewport.xSpan * 0.005)
            )
            var segments: [ClosedRange<Double>] = []
            if lower < -poleHalfGap {
                segments.append(lower...(-poleHalfGap))
            }
            if upper > poleHalfGap {
                segments.append(poleHalfGap...upper)
            }
            return segments
        }
    }

    public mutating func applyDrag(
        from base: GraphViewport,
        translationWidth: Double,
        translationHeight: Double,
        plotWidth: Double,
        plotHeight: Double
    ) {
        guard base.isValid, translationWidth.isFinite, translationHeight.isFinite,
              plotWidth.isFinite, plotHeight.isFinite, plotWidth > 1.0, plotHeight > 1.0 else { return }
        let dx = -(translationWidth / plotWidth) * base.xSpan
        let dy = (translationHeight / plotHeight) * base.ySpan
        let candidate = GraphViewport(
            xMin: base.xMin + dx,
            xMax: base.xMax + dx,
            yMin: base.yMin + dy,
            yMax: base.yMax + dy
        )
        if candidate.isValid { viewport = candidate }
    }

    public mutating func applyMagnification(from base: GraphViewport, magnification: Double) {
        guard base.isValid, magnification.isFinite, magnification > 0 else { return }
        let clampedMag = max(0.05, min(20.0, magnification))
        let xCenter = (base.xMin + base.xMax) * 0.5
        let yCenter = (base.yMin + base.yMax) * 0.5
        let newXSpan = max(0.25, min(80.0, base.xSpan / clampedMag))
        let newYSpan = max(0.4, min(128.0, base.ySpan / clampedMag))
        let candidate = GraphViewport(
            xMin: xCenter - newXSpan * 0.5,
            xMax: xCenter + newXSpan * 0.5,
            yMin: yCenter - newYSpan * 0.5,
            yMax: yCenter + newYSpan * 0.5
        )
        if candidate.isValid { viewport = candidate }
    }

    public mutating func zoomByFactor(_ factor: Double) {
        applyMagnification(from: viewport, magnification: factor)
    }

    public mutating func resetViewport() {
        viewport = .defaultViewport
    }

    public var diagnosticSummary: String {
        let posix = Locale(identifier: "en_US_POSIX")
        let domCount = continuousPlotDomains.count
        let rangePart = String(
            format: "fn=%@|x=[%.2f,%.2f]|y=[%.2f,%.2f]|segments=%d",
            locale: posix,
            showingEditorPolynomial ? "editor-polynomial" : selectedFunction.rawValue,
            viewport.xMin,
            viewport.xMax,
            viewport.yMin,
            viewport.yMax,
            domCount
        )
        if showingEditorPolynomial { return rangePart }
        switch selectedFunction {
        case .quadratic:
            let samplePart = String(
                format: "f(-1)=%.2f,f(0)=%.2f,f(1)=%.2f",
                locale: posix,
                evaluate(at: -1.0),
                evaluate(at: 0.0),
                evaluate(at: 1.0)
            )
            return "\(rangePart)|\(samplePart)"
        case .reciprocal:
            let zeroText = evaluate(at: 0.0).isNaN ? "nan" : "finite"
            let samplePart = String(
                format: "f(-1)=%.2f,f(0)=%@,f(1)=%.2f",
                locale: posix,
                evaluate(at: -1.0),
                zeroText,
                evaluate(at: 1.0)
            )
            return "\(rangePart)|\(samplePart)"
        }
    }
}
