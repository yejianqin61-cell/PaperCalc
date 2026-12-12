import Foundation
import MathEditorCore

public struct AbsorbTransition: Equatable, Sendable {
    public let beforeSnapshot: EditorSnapshot
    public let afterSnapshot: EditorSnapshot
    public let parentCellPath: [CursorPath]
    public let absorbedRange: Range<Int>
    public let fractionAtomIndex: Int
    public let absorbedDisplayText: String

    public var numeratorCellPath: [CursorPath] {
        parentCellPath + [CursorPath(atom: fractionAtomIndex, slot: .numerator)]
    }

    /// Detects fraction absorption strictly by comparing `before` and `after` snapshots,
    /// without re-implementing any input rule in the UI layer.
    public static func detect(before: EditorSnapshot, after: EditorSnapshot) -> AbsorbTransition? {
        let parentPath = before.cursor.path
        let beforeOffset = before.cursor.position
        guard beforeOffset > 0,
              after.cursor.path.count == parentPath.count + 1,
              Array(after.cursor.path.dropLast()) == parentPath,
              let lastStep = after.cursor.path.last,
              lastStep.slot == .denominator,
              let beforeNodes = nodes(in: before.expression, at: parentPath),
              let afterNodes = nodes(in: after.expression, at: parentPath),
              afterNodes.indices.contains(lastStep.atom),
              case let .fraction(numeratorNodes, denominatorNodes) = afterNodes[lastStep.atom],
              !numeratorNodes.isEmpty,
              denominatorNodes.isEmpty,
              lastStep.atom < beforeOffset,
              beforeOffset <= beforeNodes.count else {
            return nil
        }

        let absorbedSlice = Array(beforeNodes[lastStep.atom..<beforeOffset])
        guard absorbedSlice == numeratorNodes else { return nil }

        return AbsorbTransition(
            beforeSnapshot: before,
            afterSnapshot: after,
            parentCellPath: parentPath,
            absorbedRange: lastStep.atom..<beforeOffset,
            fractionAtomIndex: lastStep.atom,
            absorbedDisplayText: plainText(for: numeratorNodes)
        )
    }

    private static func nodes(in root: [FormulaNode], at path: [CursorPath]) -> [FormulaNode]? {
        var current = root
        for step in path {
            guard current.indices.contains(step.atom) else { return nil }
            switch (current[step.atom], step.slot) {
            case let (.fraction(num, _), .numerator): current = num
            case let (.fraction(_, den), .denominator): current = den
            case let (.function(_, arg, _), .argument): current = arg
            case let (.paren(content, _), .content): current = content
            case let (.abs(content, _), .content): current = content
            case let (.power(base, _), .base): current = base
            case let (.power(_, exponent), .exponent): current = exponent
            case let (.radical(index?, _), .index): current = index
            case let (.radical(_, radicand), .radicand): current = radicand
            case let (.log(base?, _), .base): current = base
            case let (.log(_, argument), .argument): current = argument
            case let (.integral(lower, _, _, _), .lower), let (.sum(lower, _, _), .lower): current = lower
            case let (.integral(_, upper, _, _), .upper), let (.sum(_, upper, _), .upper): current = upper
            case let (.integral(_, _, body, _), .body),
                 let (.sum(_, _, body), .body),
                 let (.derivative(_, body), .body):
                current = body
            default: return nil
            }
        }
        return current
    }

    static func plainText(for nodes: [FormulaNode]) -> String {
        nodes.map { node in
            switch node {
            case let .number(t), let .variable(t), let .operatorSymbol(t): return t
            case let .fraction(n, d): return "\(plainText(for: n))/\(plainText(for: d))"
            case let .function(fn, a, _): return "\(fn)(\(plainText(for: a)))"
            case let .paren(content, _): return "(\(plainText(for: content)))"
            case let .abs(content, _): return "|\(plainText(for: content))|"
            case let .power(base, exponent): return "\(plainText(for: base))^(\(plainText(for: exponent)))"
            case let .radical(index, radicand): return "sqrt[\(index.map(plainText(for:)) ?? "")](\(plainText(for: radicand)))"
            case let .log(base, argument): return "log[\(base.map(plainText(for:)) ?? "")](\(plainText(for: argument)))"
            case let .integral(lower, upper, body, variable): return "int[\(plainText(for: lower)),\(plainText(for: upper))](\(plainText(for: body)))d\(variable)"
            case let .sum(lower, upper, body): return "sum[\(plainText(for: lower)),\(plainText(for: upper))](\(plainText(for: body)))"
            case let .derivative(variable, body): return "d/d\(variable)(\(plainText(for: body)))"
            }
        }.joined()
    }
}

public enum AbsorbAnimationStage: Equatable, Sendable {
    case idle
    case flash(AbsorbTransition)
    case fly(AbsorbTransition, progress: Double)
}

@MainActor
public final class AbsorbAnimator {
    public let flashDurationMs: Int = 50
    public let flyDurationMs: Int = 100
    public var totalDurationMs: Int { flashDurationMs + flyDurationMs }

    public private(set) var stage: AbsorbAnimationStage = .idle
    public private(set) var queuedKeys: [String] = []

    public var isAnimating: Bool {
        if case .idle = stage { return false }
        return true
    }

    private var animationTask: Task<Void, Never>?
    public var onStageChange: (() -> Void)?

    public init() {}

    public func enqueue(_ key: String) {
        queuedKeys.append(key)
    }

    public func start(
        transition: AbsorbTransition,
        reduceMotion: Bool = false,
        onDrainQueue: @escaping @MainActor ([String]) -> Void
    ) {
        animationTask?.cancel()
        stage = .flash(transition)
        onStageChange?()

        animationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let clock = ContinuousClock()
            let startInstant = clock.now
            let flashDeadline = startInstant.advanced(by: .milliseconds(self.flashDurationMs))
            let totalDeadline = startInstant.advanced(by: .milliseconds(self.totalDurationMs))

            // 0 -> 50ms: amber flash on absorbed preceding term
            let flashRemaining = clock.now.duration(to: flashDeadline)
            if flashRemaining > .zero {
                try? await Task.sleep(for: flashRemaining, tolerance: .milliseconds(2))
            }
            guard !Task.isCancelled else { return }

            if reduceMotion {
                let remaining = clock.now.duration(to: totalDeadline)
                if remaining > .zero {
                    try? await Task.sleep(for: remaining, tolerance: .milliseconds(2))
                }
                guard !Task.isCancelled else { return }
            } else {
                // 50 -> 150ms: deadline-bounded ease-out fly-in without cumulative sleep drift
                while clock.now < totalDeadline {
                    let elapsedAfterFlash = flashDeadline.duration(to: clock.now)
                    let flySec = Double(elapsedAfterFlash.components.seconds)
                        + Double(elapsedAfterFlash.components.attoseconds) * 1e-18
                    let linear = min(1.0, max(0.0, flySec / (Double(self.flyDurationMs) / 1000.0)))
                    let eased = 1.0 - (1.0 - linear) * (1.0 - linear)
                    self.stage = .fly(transition, progress: eased)
                    self.onStageChange?()

                    let rem = clock.now.duration(to: totalDeadline)
                    if rem <= .zero { break }
                    let stepSleep = rem < .milliseconds(16) ? rem : .milliseconds(16)
                    try? await Task.sleep(for: stepSleep, tolerance: .milliseconds(2))
                    guard !Task.isCancelled else { return }
                }
            }

            self.stage = .idle
            let drained = self.queuedKeys
            self.queuedKeys.removeAll()
            self.onStageChange?()
            if !drained.isEmpty {
                onDrainQueue(drained)
            }
        }
    }

    public func waitForCompletion() async {
        await animationTask?.value
    }

    public func cancel() {
        animationTask?.cancel()
        animationTask = nil
        stage = .idle
        queuedKeys.removeAll()
        onStageChange?()
    }
}

public enum AngleUnit: String, CaseIterable, Equatable, Hashable, Sendable {
    case deg = "DEG"
    case rad = "RAD"

    public var visibleText: String { rawValue }

    public mutating func toggle() {
        self = (self == .deg) ? .rad : .deg
    }
}

@MainActor
public final class CalculatorScreenModel {
    /// ponytail: 18pt per writing-order cursor step when no MTMathUILabel layout is mounted.
    public static let trackpadPointsPerStep: Double = 18.0
    private static let queuedShiftLeft = "\u{0}shift-left"
    private static let queuedShiftRight = "\u{0}shift-right"

    public private(set) var editor = MathEditor()
    public private(set) var calculationResult: String?
    public private(set) var diagnostics: [FormulaDiagnostic] = []
    public var isFormulaTooComplex: Bool { diagnostics.contains { $0.kind == .tooComplex } }
    public private(set) var isShowingDecimal = false
    public private(set) var displayPrecision = ExactCalculation.Value.displayPrecisionRange.lowerBound
    private let settingsDefaults: UserDefaults?
    private static let precisionDefaultsKey = "PaperCalc.displayPrecision"
    private static let angleDefaultsKey = "PaperCalc.angleUnit"
    private var evaluation: Result<ExactCalculation.Value, Error>?
    private var submittedValue: ExactCalculation.Value?
    private let squareRoot: ((String) throws -> String)?
    private let squareRootFraction: ((String, String) throws -> String)?
    private let asynchronousSquareRoot: (@Sendable (String, String) async throws -> String)?
    private let asynchronousNthRoot: (@Sendable (String, String, Int64) async throws -> String)?
    private let asynchronousRatioDecimal: (@Sendable (String, String) async throws -> String)?
    private var scheduledIntegerProgram = false
    private var scheduledExactCalculus = false
    private let asynchronousExactIntegerProgram: (@Sendable (String) async throws -> String)?
    private let asynchronousDifferentiation: (@Sendable (String, String) async throws -> String)?
    private let asynchronousEquationSolver: (@Sendable (String, String) async throws -> [String])?
    private let asynchronousApproximateProgram: (@Sendable (String) async throws -> String)?
    private var scheduledRootExact: String?
    private let factorial: ((Int) throws -> String)?
    private let asynchronousFactorial: (@Sendable (Int) async throws -> String)?
    private let asynchronousCombinatorial: (@Sendable (Int, Int, Bool) async throws -> String)?
    private let asynchronousTrigonometric: (@Sendable (String, String, String, Bool) async throws -> String)?
    private let asynchronousHyperbolic: (@Sendable (String, String, String) async throws -> String)?
    private let asynchronousExponential: (@Sendable (Bool, String, String) async throws -> String)?
    private let asynchronousRationalPower: (@Sendable (String, String, String, String) async throws -> String)?
    private let asynchronousIntegerPower: (@Sendable (String, Int) async throws -> String)?
    private let asynchronousLogarithm: (@Sendable (String, String, Bool) async throws -> String)?
    private let asynchronousArbitraryLogarithm: (@Sendable (String, String, String, String) async throws -> String)?
    private var scheduledApproximation = false
    private let historyStore: (any CalculationHistoryAccess)?
    public private(set) var historyError: String?
    public private(set) var hasUnrefreshedHistoryAnswer = false
    public private(set) var hasHistorySearchFailure = false
    public var needsHistoryReadRetry: Bool { hasUnrefreshedHistoryAnswer || hasHistorySearchFailure }
    public private(set) var historyRevision: UInt64 = 0
    private struct PendingHistory {
        let entry: CalculationHistoryEntry
        let answer: String
        let approximation: String?
    }
    private var pendingHistory: [PendingHistory] = []
    public private(set) var hasDurableHistoryRecoveryFailure = false
    public var pendingHistoryCount: Int { pendingHistory.count }
    public var pendingHistoryNotice: String? {
        if hasDurableHistoryRecoveryFailure {
            return "历史恢复未完成；部分记录可能尚未写入日志，退出后可能无法恢复。"
        }
        guard !pendingHistory.isEmpty else { return nil }
        return "\(pendingHistory.count) 条记录等待确认保存，退出应用后可能无法恢复。"
    }
    public private(set) var answerError: String?
    private var lastAnswer: String?
    private var lastAnswerApproximation: String?
    private enum VariableAction { case store, recall, clear }
    private var variableAction: VariableAction?
    private let variableStore: CalculationVariableStore?
    private var variableValues: [String: String] = [:]
    private var restoredVariableBindings: [String: String]?
    public var isUsingHistoricalVariables: Bool {
        restoredVariableBindings != nil && !diagnostics.contains(where: { $0.kind == .tooComplex }) && resolvedSnapshot(snapshot).expression != snapshot.expression
    }
    public private(set) var variableMessage: String?
    private let calculationScheduler: CalculationScheduler
    private var pendingCalculationSubmission = false
    private let piDecimalScheduler = CalculationScheduler()
    public var isCalculationLoading: Bool { calculationScheduler.state == .loading }
    public var hasDerivativeResult: Bool {
        guard snapshot.expression.count == 1, case .derivative = snapshot.expression[0],
              case let .success(value) = calculationScheduler.state else { return false }
        return calculationResult == value
    }
    public var derivativeExplanation: [String]? {
        guard hasDerivativeResult, let result = calculationResult else { return nil }
        return DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: angleUnit == .deg)
    }
    public var equationExplanation: [String]? {
        guard case let .success(value) = calculationScheduler.state, calculationResult != nil else { return nil }
        if calculationResult == value, let degenerate = try? DegenerateLinearEquation.classify(snapshot), value == degenerate.result { return degenerate.steps }
        if let steps = BoundedEquationExplanation.steps(for: graphSnapshot, result: value),
           calculationResult == value || (isShowingDecimal && (submittedEquationValue != nil || submittedAbsoluteValues != nil)) { return steps }
        if let quadratic = try? QuadraticEquationRequest.compile(snapshot),
           let expected = try? quadratic.verifiedResult(roots: quadratic.roots), value == expected,
           calculationResult == value || (isShowingDecimal && (submittedEquationValue != nil || submittedQuadraticValues != nil || submittedQuadraticRadical != nil)) { return quadratic.steps }
        if let cubic = try? CubicEquationRequest.compile(graphSnapshot),
           let expected = try? cubic.verifiedResult(roots: cubic.roots), value == expected,
           calculationResult == value || (isShowingDecimal && (submittedCubicValues != nil || submittedCubicRadical != nil)) { return cubic.steps }
        guard let request = try? LinearEquationRequest.compile(snapshot), value == "x = \(request.root)",
              calculationResult == value || (isShowingDecimal && submittedEquationValue != nil) else { return nil }
        return request.steps
    }

    private var submittedEquationValue: ExactCalculation.Value? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state else { return nil }
        let root: String
        if let request = try? LinearEquationRequest.compile(snapshot), value == "x = \(request.root)" {
            root = request.root
        } else if let request = try? QuadraticEquationRequest.compile(snapshot), request.roots.count == 1,
                  let single = request.roots.first, value == "x = \(single)" {
            root = single
        } else if let answer = Self.reusableNewEquationAnswer(result: value, snapshot: graphSnapshot) {
            root = answer
        } else { return nil }
        guard let operand = exactOperand(root) else { return nil }
        return try? ExactCalculation.value(for: EditorSnapshot(expression: [operand], cursor: Cursor()))
    }

    private var submittedQuadraticValues: [ExactCalculation.Value]? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state,
              let request = try? QuadraticEquationRequest.compile(snapshot), request.roots.count > 1,
              let expected = try? request.verifiedResult(roots: request.roots), value == expected else { return nil }
        let values = request.roots.compactMap { root -> ExactCalculation.Value? in
            guard let operand = exactOperand(root) else { return nil }
            return try? ExactCalculation.value(for: EditorSnapshot(expression: [operand], cursor: Cursor()))
        }
        return values.count == request.roots.count ? values : nil
    }

    private var submittedAbsoluteValues: [ExactCalculation.Value]? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state,
              value.hasPrefix("x = "), LinearAbsoluteEquation.isCandidate(graphSnapshot),
              let expected = try? LinearAbsoluteEquation.solve(graphSnapshot), value == expected else { return nil }
        let roots = String(value.dropFirst(4)).components(separatedBy: ", ")
        guard roots.count == 2 else { return nil }
        let values = roots.compactMap { root -> ExactCalculation.Value? in
            guard let operand = exactOperand(root) else { return nil }
            return try? ExactCalculation.value(for: EditorSnapshot(expression: [operand], cursor: Cursor()))
        }
        return values.count == 2 ? values : nil
    }

    private var submittedCubicValues: [ExactCalculation.Value]? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state,
              let request = try? CubicEquationRequest.compile(graphSnapshot),
              let expected = try? request.verifiedResult(roots: request.roots), value == expected else { return nil }
        let values = request.roots.compactMap { root -> ExactCalculation.Value? in
            guard let operand = exactOperand(root) else { return nil }
            return try? ExactCalculation.value(for: EditorSnapshot(expression: [operand], cursor: Cursor()))
        }
        return values.count == request.roots.count ? values : nil
    }

    private var submittedCubicRadical: (exact: String, decimal: String)? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state,
              let request = try? CubicEquationRequest.compile(graphSnapshot),
              let expected = try? request.verifiedResult(roots: request.roots), value == expected,
              let presentation = request.radicalPresentation,
              let factor = exactOperand(presentation.factor),
              let factorValue = try? ExactCalculation.value(for: EditorSnapshot(expression: [factor], cursor: Cursor())) else { return nil }
        let magnitude = roundedApproximation(presentation.magnitude)
        let decimals = request.roots.map { root in
            if root == presentation.negative { return "-" + magnitude }
            if root == presentation.positive { return magnitude }
            return factorValue.decimal(significantDigits: displayPrecision)
        }
        return (expected, "x ≈ " + decimals.joined(separator: ", "))
    }

    private var submittedQuadraticRadical: (exact: String, magnitude: String)? {
        guard calculationResult != nil, case let .success(value) = calculationScheduler.state,
              let request = try? QuadraticEquationRequest.compile(snapshot),
              let expected = try? request.verifiedResult(roots: request.roots), value == expected,
              let magnitude = request.radicalDecimalMagnitude else { return nil }
        return (expected, magnitude)
    }

    private let combinatorial: ((Int, Int, Bool) throws -> String)?
    private let logarithm: ((String, String, Bool) throws -> String)?
    private let arbitraryLogarithm: ((String, String, String, String) throws -> String)?
    private let trigonometric: ((String, String, String, Bool) throws -> String)?
    private let hyperbolic: ((String, String, String) throws -> String)?
    private let exponential: ((Bool, String, String) throws -> String)?
    private var approximateResult: String?
    private var approximateSubmitted = false
    private var largeIntegerResult: String?
    private var rootResult: (exact: String, decimal: String)?
    private var rootSubmitted = false

    public var calculationPreview: String? {
        if let approximateResult { return "≈" + roundedApproximation(approximateResult) }
        if let largeIntegerResult { return largeIntegerResult }
        if let rootResult { return rootResult.exact }
        guard case let .success(value) = evaluation else { return nil }
        return value.exact
    }

    public var canToggleCalculationFormat: Bool {
        if rootSubmitted { return rootResult != nil }
        if submittedCubicRadical != nil { return true }
        if let values = submittedCubicValues { return values.contains { $0.exact != $0.decimal(significantDigits: displayPrecision) } }
        if submittedQuadraticRadical != nil { return true }
        if let values = submittedQuadraticValues { return values.contains { $0.exact != $0.decimal(significantDigits: displayPrecision) } }
        if let values = submittedAbsoluteValues { return values.contains { $0.exact != $0.decimal(significantDigits: displayPrecision) } }
        if let value = submittedEquationValue { return value.exact != value.decimal(significantDigits: displayPrecision) }
        guard let value = submittedValue else { return false }
        return value.exact != value.decimal(significantDigits: displayPrecision)
    }
    public let animator = AbsorbAnimator()
    public var enableAnimation: Bool
    public var reduceMotion: Bool
    public var angleUnit: AngleUnit = .deg {
        didSet {
            if oldValue != angleUnit, !diagnostics.contains(where: { $0.kind == .tooComplex }), containsAngleSensitiveFunction(snapshot.expression) {
                refreshCalculation(for: snapshot)
            }
            onStateChange?()
        }
    }
    public internal(set) var isTrackpadActive: Bool = false
    internal var trackpadAnchorCoords: (x: Double, y: Double)?
    internal var trackpadAnchorCursor: Cursor?
    public var onStateChange: (() -> Void)?

    public var snapshot: EditorSnapshot {
        editor.snapshot
    }

    /// Resolve stored or historical bindings for graph compilation without changing the editor.
    public var graphSnapshot: EditorSnapshot {
        guard !diagnostics.contains(where: { $0.kind == .tooComplex }) else { return snapshot }
        return resolvedSnapshot(snapshot)
    }

    /// Latest saved polynomial, evaluated with the bindings recorded for that entry.
    public func latestGraphComparison() -> (polynomial: PolynomialGraph, formula: String)? {
        guard let historyStore, let entries = try? historyStore.load() else { return nil }
        for entry in entries {
            guard !FormulaValidator.validate(entry.snapshot).contains(where: { $0.kind == .tooComplex }) else { continue }
            let resolved = resolvedSnapshot(entry.snapshot, bindings: entry.variableBindings ?? [:])
            if let polynomial = try? PolynomialGraph(snapshot: resolved) {
                return (polynomial, entry.formulaText)
            }
        }
        return nil
    }

    public var visibleAngleUnitText: String {
        angleUnit.visibleText
    }

    public init(enableAnimation: Bool = true, reduceMotion: Bool = false,
                squareRoot: ((String) throws -> String)? = nil,
                squareRootFraction: ((String, String) throws -> String)? = nil,
                asynchronousSquareRoot: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousNthRoot: (@Sendable (String, String, Int64) async throws -> String)? = nil,
                asynchronousRatioDecimal: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousExactIntegerProgram: (@Sendable (String) async throws -> String)? = nil,
                asynchronousDifferentiation: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousEquationSolver: (@Sendable (String, String) async throws -> [String])? = nil,
                asynchronousApproximateProgram: (@Sendable (String) async throws -> String)? = nil,
                factorial: ((Int) throws -> String)? = nil,
                asynchronousFactorial: (@Sendable (Int) async throws -> String)? = nil,
                asynchronousCombinatorial: (@Sendable (Int, Int, Bool) async throws -> String)? = nil,
                asynchronousTrigonometric: (@Sendable (String, String, String, Bool) async throws -> String)? = nil,
                asynchronousHyperbolic: (@Sendable (String, String, String) async throws -> String)? = nil,
                asynchronousExponential: (@Sendable (Bool, String, String) async throws -> String)? = nil,
                asynchronousRationalPower: (@Sendable (String, String, String, String) async throws -> String)? = nil,
                asynchronousIntegerPower: (@Sendable (String, Int) async throws -> String)? = nil,
                asynchronousLogarithm: (@Sendable (String, String, Bool) async throws -> String)? = nil,
                asynchronousArbitraryLogarithm: (@Sendable (String, String, String, String) async throws -> String)? = nil,
                calculationScheduler: CalculationScheduler? = nil,
                historyStore: (any CalculationHistoryAccess)? = nil,
                variableStore: CalculationVariableStore? = nil,
                precisionDefaults: UserDefaults? = nil,
                combinatorial: ((Int, Int, Bool) throws -> String)? = nil,
                logarithm: ((String, String, Bool) throws -> String)? = nil,
                arbitraryLogarithm: ((String, String, String, String) throws -> String)? = nil,
                trigonometric: ((String, String, String, Bool) throws -> String)? = nil,
                hyperbolic: ((String, String, String) throws -> String)? = nil,
                exponential: ((Bool, String, String) throws -> String)? = nil) {
        self.settingsDefaults = precisionDefaults
        if let stored = precisionDefaults?.object(forKey: Self.precisionDefaultsKey) as? Int,
           ExactCalculation.Value.displayPrecisionRange.contains(stored) {
            self.displayPrecision = stored
        }
        if let stored = precisionDefaults?.string(forKey: Self.angleDefaultsKey), let unit = AngleUnit(rawValue: stored) {
            self.angleUnit = unit
        }
        self.squareRoot = squareRoot
        self.squareRootFraction = squareRootFraction
        self.asynchronousSquareRoot = asynchronousSquareRoot
        self.asynchronousNthRoot = asynchronousNthRoot
        self.asynchronousRatioDecimal = asynchronousRatioDecimal
        self.asynchronousExactIntegerProgram = asynchronousExactIntegerProgram
        self.asynchronousDifferentiation = asynchronousDifferentiation
        self.asynchronousEquationSolver = asynchronousEquationSolver
        self.asynchronousApproximateProgram = asynchronousApproximateProgram
        self.factorial = factorial
        self.asynchronousFactorial = asynchronousFactorial
        self.asynchronousCombinatorial = asynchronousCombinatorial
        self.asynchronousTrigonometric = asynchronousTrigonometric
        self.asynchronousHyperbolic = asynchronousHyperbolic
        self.asynchronousExponential = asynchronousExponential
        self.asynchronousRationalPower = asynchronousRationalPower
        self.asynchronousIntegerPower = asynchronousIntegerPower
        self.asynchronousLogarithm = asynchronousLogarithm
        self.asynchronousArbitraryLogarithm = asynchronousArbitraryLogarithm
        self.historyStore = historyStore
        self.variableStore = variableStore
        self.calculationScheduler = calculationScheduler ?? CalculationScheduler()
        self.combinatorial = combinatorial
        self.logarithm = logarithm
        self.arbitraryLogarithm = arbitraryLogarithm
        self.trigonometric = trigonometric
        self.hyperbolic = hyperbolic
        self.exponential = exponential
        self.enableAnimation = enableAnimation
        self.reduceMotion = reduceMotion
        if let variableStore {
            do { self.variableValues = try variableStore.load() }
            catch { self.variableMessage = "变量读取失败" }
        }
        if let historyStore {
            if let journaled = historyStore as? any RecoverableHistoryAccess {
                do { try journaled.recover() }
                catch { self.hasDurableHistoryRecoveryFailure = true; updateHistoryError(nil) }
            }
            do {
                try refreshLastAnswer(from: historyStore)
            } catch { updateHistoryError("历史读取失败") }
        }
        self.calculationScheduler.onStateChange = { [weak self] state in
            guard let self else { return }
            switch state {
            case let .success(value):
                if self.scheduledExactCalculus, let operand = self.exactOperand(value),
                   let exact = try? ExactCalculation.value(for: EditorSnapshot(expression: [operand], cursor: Cursor())) {
                    self.evaluation = .success(exact)
                    if self.pendingCalculationSubmission {
                        self.submittedValue = exact
                        self.isShowingDecimal = false
                        self.calculationResult = exact.exact
                    }
                } else if let exact = self.scheduledRootExact {
                    self.rootResult = (exact: exact, decimal: value)
                    if self.pendingCalculationSubmission {
                        self.rootSubmitted = true
                        self.isShowingDecimal = false
                        self.calculationResult = exact
                    }
                } else if self.scheduledIntegerProgram, value.contains("\n") {
                    let parts = value.split(separator: "\n", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        self.rootResult = (exact: parts[0], decimal: parts[1])
                        if self.pendingCalculationSubmission {
                            self.rootSubmitted = true
                            self.isShowingDecimal = false
                            self.calculationResult = parts[0]
                        }
                    }
                } else if self.scheduledApproximation {
                    self.approximateResult = value
                    if self.pendingCalculationSubmission {
                        self.approximateSubmitted = true
                        self.calculationResult = "≈" + self.roundedApproximation(value)
                    }
                } else {
                    self.largeIntegerResult = value
                    if self.pendingCalculationSubmission { self.calculationResult = value }
                }
                if self.pendingCalculationSubmission {
                    self.recordHistory()
                    if self.scheduledExactCalculus, self.largeIntegerResult == value { self.preparePiDecimal(value) }
                }
                self.pendingCalculationSubmission = false
            case .timedOut:
                self.calculationResult = "计算超时"
                self.pendingCalculationSubmission = false
            case .failure:
                self.calculationResult = self.calculationFailureText(self.calculationScheduler.failure)
                self.pendingCalculationSubmission = false
            default: break
            }
            self.onStateChange?()
        }
        self.animator.onStageChange = { [weak self] in
            self?.onStateChange?()
        }
    }

    public func toggleCalculationFormat() {
        if let radical = submittedCubicRadical {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? radical.decimal : radical.exact
            onStateChange?()
            return
        }
        if let values = submittedCubicValues, canToggleCalculationFormat {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? "x ≈ " + values.map { $0.decimal(significantDigits: displayPrecision) }.joined(separator: ", ") : "x = " + values.map(\.exact).joined(separator: ", ")
            onStateChange?()
            return
        }
        if let radical = submittedQuadraticRadical {
            isShowingDecimal.toggle()
            let magnitude = roundedApproximation(radical.magnitude)
            calculationResult = isShowingDecimal ? "x ≈ -\(magnitude), \(magnitude)" : radical.exact
            onStateChange?()
            return
        }
        if let values = submittedQuadraticValues, canToggleCalculationFormat {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? "x ≈ " + values.map { $0.decimal(significantDigits: displayPrecision) }.joined(separator: ", ") : "x = " + values.map(\.exact).joined(separator: ", ")
            onStateChange?()
            return
        }
        if let values = submittedAbsoluteValues, canToggleCalculationFormat {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? "x ≈ " + values.map { $0.decimal(significantDigits: displayPrecision) }.joined(separator: ", ") : "x = " + values.map(\.exact).joined(separator: ", ")
            onStateChange?()
            return
        }
        if let value = submittedEquationValue, canToggleCalculationFormat {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? "x ≈ " + value.decimal(significantDigits: displayPrecision) : "x = " + value.exact
            onStateChange?()
            return
        }
        if rootSubmitted, let rootResult {
            isShowingDecimal.toggle()
            calculationResult = isShowingDecimal ? roundedApproximation(rootResult.decimal) : rootResult.exact
            onStateChange?()
            return
        }
        guard let value = submittedValue, canToggleCalculationFormat else { return }
        isShowingDecimal.toggle()
        calculationResult = isShowingDecimal ? value.decimal(significantDigits: displayPrecision) : value.exact
        onStateChange?()
    }

    public func setDisplayPrecision(_ precision: Int) {
        guard ExactCalculation.Value.displayPrecisionRange.contains(precision) else { return }
        settingsDefaults?.set(precision, forKey: Self.precisionDefaultsKey)
        guard precision != displayPrecision else { return }
        displayPrecision = precision
        if approximateSubmitted, let approximateResult {
            calculationResult = "≈" + roundedApproximation(approximateResult)
        } else if isShowingDecimal, let radical = submittedCubicRadical {
            calculationResult = radical.decimal
        } else if isShowingDecimal, let values = submittedCubicValues {
            calculationResult = "x ≈ " + values.map { $0.decimal(significantDigits: precision) }.joined(separator: ", ")
        } else if isShowingDecimal, let radical = submittedQuadraticRadical {
            let magnitude = roundedApproximation(radical.magnitude)
            calculationResult = "x ≈ -\(magnitude), \(magnitude)"
        } else if isShowingDecimal, let values = submittedQuadraticValues {
            calculationResult = "x ≈ " + values.map { $0.decimal(significantDigits: precision) }.joined(separator: ", ")
        } else if isShowingDecimal, let values = submittedAbsoluteValues {
            calculationResult = "x ≈ " + values.map { $0.decimal(significantDigits: precision) }.joined(separator: ", ")
        } else if isShowingDecimal, let value = submittedEquationValue {
            calculationResult = "x ≈ " + value.decimal(significantDigits: precision)
        } else if isShowingDecimal, rootSubmitted, let rootResult {
            calculationResult = roundedApproximation(rootResult.decimal)
        } else if isShowingDecimal, let value = submittedValue {
            isShowingDecimal = canToggleCalculationFormat
            calculationResult = value.decimal(significantDigits: precision)
        }
        onStateChange?()
    }

    public func toggleAngleUnit() {
        angleUnit.toggle()
        settingsDefaults?.set(angleUnit.rawValue, forKey: Self.angleDefaultsKey)
    }

    @discardableResult
    public func moveCursor(to cursor: Cursor) -> Bool {
        let before = editor.snapshot
        let hadSelection = editor.selection != nil
        let moved = editor.moveCursor(to: cursor)
        if moved && (editor.snapshot != before || hadSelection) {
            onStateChange?()
        }
        return moved
    }

    /// Updates a direct-manipulation selection without adding an undo step.
    @discardableResult
    public func select(from anchor: Cursor, to focus: Cursor) -> Bool {
        guard !animator.isAnimating else { return false }
        let before = editor.snapshot
        let previousSelection = editor.selection
        guard editor.select(from: anchor, to: focus) else { return false }
        if editor.snapshot != before || editor.selection != previousSelection {
            onStateChange?()
        }
        return true
    }

    @discardableResult
    public func moveCursorByAccessibilityStep(_ delta: Int) -> Bool {
        guard !animator.isAnimating, delta == -1 || delta == 1 else { return false }
        guard let target = FormulaAccessibility.cursorStep(in: editor.snapshot, delta: delta) else { return false }
        return moveCursor(to: target)
    }

    public func handleTrackpad(_ event: TrackpadEvent) {
        switch event {
        case .began:
            isTrackpadActive = true
            trackpadAnchorCursor = editor.cursor
            trackpadAnchorCoords = nil
            onStateChange?()
        case let .moved(dx, _):
            guard isTrackpadActive, let anchorCursor = trackpadAnchorCursor else { return }
            let steps = Int((dx / Self.trackpadPointsPerStep).rounded(.towardZero))
            let target = editor.cursorByStepping(from: anchorCursor, delta: steps)
            _ = moveCursor(to: target)
        case .ended:
            guard isTrackpadActive else { return }
            isTrackpadActive = false
            trackpadAnchorCursor = nil
            trackpadAnchorCoords = nil
            onStateChange?()
        }
    }

    public func sendKey(_ uiLabel: String) {
        if animator.isAnimating {
            animator.enqueue(uiLabel)
            onStateChange?()
            return
        }
        applyImmediate(uiLabel, allowStartingAnimation: enableAnimation)
    }

    /// Returns false for keys that should remain available to the host system.
    @discardableResult
    public func sendHardwareKey(_ key: HardwareKeyboardKey, modifiers: HardwareKeyboardModifiers = [], isTextInputFocused: Bool = false) -> Bool {
        guard !isTextInputFocused else { return false }
        if diagnostics.contains(where: { $0.kind == .tooComplex }), modifiers == [.shift], key == .left || key == .right {
            answerError = "算式过于复杂，请先撤销或清空"
            onStateChange?()
            return true
        }
        if modifiers == [.shift], key == .left || key == .right {
            if animator.isAnimating {
                animator.enqueue(key == .left ? Self.queuedShiftLeft : Self.queuedShiftRight)
                onStateChange?()
                return true
            }
            var anchor = editor.cursor
            if let selection = editor.selection, selection.path == editor.cursor.path {
                anchor.position = editor.cursor.position == selection.range.lowerBound
                    ? selection.range.upperBound : selection.range.lowerBound
            }
            var focus = editor.cursor
            focus.position += key == .left ? -1 : 1
            guard editor.select(from: anchor, to: focus) else { return true }
            onStateChange?()
            return true
        }
        guard let label = HardwareKeyboardMapping.label(for: key, modifiers: modifiers) else { return false }
        sendKey(label)
        return true
    }

    private func applyImmediate(_ uiLabel: String, allowStartingAnimation: Bool) {
        let mapped = KeyMap.editorKey(for: uiLabel)
        if diagnostics.contains(where: { $0.kind == .tooComplex }) {
            variableAction = nil
            variableMessage = nil
            if mapped == "undo" || mapped == "ac" {
                answerError = nil
                restoredVariableBindings = nil
                animator.cancel()
                editor.input(mapped)
                refreshCalculation(for: editor.snapshot)
            } else if mapped == "=" {
                answerError = nil
                calculationResult = diagnostics.first(where: { $0.kind == .tooComplex })?.message
            } else {
                answerError = "算式过于复杂，请先撤销或清空"
            }
            onStateChange?()
            return
        }
        if ["STO→", "RCL", "Clr"].contains(uiLabel) {
            variableAction = uiLabel == "STO→" ? .store : uiLabel == "RCL" ? .recall : .clear
            variableMessage = "请选择变量 A–F"
            onStateChange?()
            return
        }
        if let action = variableAction {
            variableAction = nil
            if CalculationVariableStore.validName(uiLabel) {
                performVariableAction(action, name: uiLabel)
                onStateChange?()
                return
            }
            variableMessage = nil
            if mapped == "ac" { onStateChange?(); return }
        }
        if mapped == "ans" {
            insertAnswer()
            onStateChange?()
            return
        }
        answerError = nil
        if mapped == "=", uiLabel != "方程＝", !editor.isEditingSummationLowerBound, submitCalculation() {
            onStateChange?()
            return
        }
        if mapped == "ac" {
            restoredVariableBindings = nil
            animator.cancel()
            editor.input(mapped)
            refreshCalculation(for: editor.snapshot)
            onStateChange?()
            return
        }

        let before = editor.snapshot
        if uiLabel == "log₂" {
            insertBinaryLogarithm()
        } else {
            guard KeyMap.isSupportedByEditorCore(mapped) else { return }
            editor.input(mapped)
        }
        let after = editor.snapshot
        if before.expression != after.expression {
            restoredVariableBindings = nil
            refreshCalculation(for: after)
        }
        onStateChange?()

        if allowStartingAnimation, !diagnostics.contains(where: { $0.kind == .tooComplex }),
           let transition = AbsorbTransition.detect(before: before, after: after) {
            animator.start(transition: transition, reduceMotion: reduceMotion) { [weak self] queued in
                guard let self else { return }
                for pending in queued {
                    if pending == Self.queuedShiftLeft {
                        _ = self.sendHardwareKey(.left, modifiers: .shift)
                    } else if pending == Self.queuedShiftRight {
                        _ = self.sendHardwareKey(.right, modifiers: .shift)
                    } else {
                        self.applyImmediate(pending, allowStartingAnimation: false)
                    }
                }
            }
        }
    }

    private func insertBinaryLogarithm() {
        editor.insertOperand(.log(base: [.number("2")], argument: []))
        let argument = CursorPath(atom: editor.cursor.position - 1, slot: .argument)
        _ = editor.moveCursor(to: Cursor(path: editor.cursor.path + [argument], position: 0))
    }

    private func refreshCalculation(for original: EditorSnapshot) {
        piDecimalScheduler.cancel()
        diagnostics = FormulaValidator.validate(original, degrees: angleUnit == .deg,
                                                bindings: restoredVariableBindings ?? variableValues)
        let blockingDiagnostic = diagnostics.first(where: \.blocksCalculation)
        let snapshot = blockingDiagnostic == nil ? resolvedSnapshot(original) : original
        pendingCalculationSubmission = false
        calculationScheduler.cancel()
        scheduledApproximation = false
        scheduledIntegerProgram = false
        scheduledExactCalculus = false
        scheduledRootExact = nil
        if let diagnostic = blockingDiagnostic {
            switch diagnostic.kind {
            case .missingOperand: evaluation = .failure(ExactCalculation.Failure.incomplete)
            case .zeroDenominator, .zeroDivisor: evaluation = .failure(ExactCalculation.Failure.divisionByZero)
            case .invalidDomain: evaluation = .failure(ExactCalculation.Failure.undefined)
            case .tooComplex: evaluation = .failure(ExactCalculation.Failure.outOfRange)
            case .ambiguousNegativePower, .nestedPower: break
            }
        } else {
            evaluation = snapshot.expression.isEmpty ? nil : Result { try ExactCalculation.value(for: snapshot) }
        }
        submittedValue = nil
        rootResult = nil
        rootSubmitted = false
        largeIntegerResult = nil
        approximateResult = nil
        approximateSubmitted = false
        if blockingDiagnostic != nil {
            calculationResult = nil
            isShowingDecimal = false
            return
        }
        if case .failure(ExactCalculation.Failure.outOfRange) = evaluation,
           snapshot.expression.count == 2,
           case let .number(text) = snapshot.expression[0],
           snapshot.expression[1] == .operatorSymbol("!"),
           let number = Int(text), (21...1000).contains(number) {
            if let asynchronousFactorial {
                calculationScheduler.start { try await asynchronousFactorial(number) }
            } else if let factorial {
                do {
                    largeIntegerResult = try factorial(number)
                } catch {
                    evaluation = .failure(error)
                }
            }
        }
        if case .failure(ExactCalculation.Failure.outOfRange) = evaluation,
           snapshot.expression.count == 3,
           case let .operatorSymbol(operation) = snapshot.expression[1],
           operation == "nCr" || operation == "nPr",
           let nValue = try? ExactCalculation.value(for: EditorSnapshot(expression: [snapshot.expression[0]], cursor: Cursor())),
           let rValue = try? ExactCalculation.value(for: EditorSnapshot(expression: [snapshot.expression[2]], cursor: Cursor())),
           let n = Int(nValue.exact), let r = Int(rValue.exact),
           (0...1000).contains(n), (0...n).contains(r) {
            if let asynchronousCombinatorial {
                let combination = operation == "nCr"
                calculationScheduler.start { try await asynchronousCombinatorial(n, r, combination) }
            } else if let combinatorial {
                do {
                    largeIntegerResult = try combinatorial(n, r, operation == "nCr")
                } catch {
                    evaluation = .failure(error)
                }
            }
        }
        if case .failure(ExactCalculation.Failure.outOfRange) = evaluation,
           snapshot.expression.count == 1,
           case let .power(base, exponent) = snapshot.expression[0], let asynchronousIntegerPower,
           let baseValue = try? ExactCalculation.value(for: EditorSnapshot(expression: base, cursor: Cursor())),
           Int64(baseValue.exact) != nil,
           let expValue = try? ExactCalculation.value(for: EditorSnapshot(expression: exponent, cursor: Cursor())),
           let power = Int(expValue.exact), (0...1000).contains(power) {
            let integer = baseValue.exact
            calculationScheduler.start { try await asynchronousIntegerPower(integer, power) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .power(base, exponent) = snapshot.expression[0],
           base == [.variable("e")] || base == [.number("10")],
           (exponential != nil || asynchronousExponential != nil) {
            do {
                let value = try ExactCalculation.value(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
                let parts = value.exact.split(separator: "/", omittingEmptySubsequences: false)
                let base10 = base == [.number("10")]
                let numerator = String(parts[0])
                let denominator = parts.count == 2 ? String(parts[1]) : "1"
                if let asynchronousExponential {
                    scheduledApproximation = true
                    calculationScheduler.start { try await asynchronousExponential(base10, numerator, denominator) }
                } else if let exponential {
                    approximateResult = try exponential(base10, numerator, denominator)
                }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .power(base, exponent) = snapshot.expression[0],
           base != [.variable("e")],
           !(base == [.number("10")] && (exponential != nil || asynchronousExponential != nil)),
           let asynchronousRationalPower {
            do {
                let baseValue = try ExactCalculation.value(for: EditorSnapshot(expression: base, cursor: Cursor()))
                let expValue = try ExactCalculation.value(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
                let bp = baseValue.exact.split(separator: "/"), ep = expValue.exact.split(separator: "/")
                let bn = String(bp[0]), bd = bp.count == 2 ? String(bp[1]) : "1"
                let en = String(ep[0]), ed = ep.count == 2 ? String(ep[1]) : "1"
                if let baseNumber = Int64(bn), let expNumber = Int64(en), let expDenominator = Int64(ed) {
                    if baseNumber < 0 && expDenominator % 2 == 0 { throw ExactCalculation.Failure.undefined }
                    if baseNumber == 0 && expNumber < 0 { throw ExactCalculation.Failure.divisionByZero }
                }
                scheduledApproximation = true
                calculationScheduler.start { try await asynchronousRationalPower(bn, bd, en, ed) }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .radical(index: index?, radicand: radicand) = snapshot.expression[0],
           let asynchronousNthRoot,
           let indexValue = try? ExactCalculation.value(for: EditorSnapshot(expression: index, cursor: Cursor())),
           let degree = Int64(indexValue.exact), degree > 0,
           let value = try? ExactCalculation.value(for: EditorSnapshot(expression: radicand, cursor: Cursor())) {
            let parts = value.exact.split(separator: "/", omittingEmptySubsequences: false)
            let numerator = String(parts[0]), denominator = parts.count == 2 ? String(parts[1]) : "1"
            scheduledRootExact = String(degree) + "√(" + value.exact + ")"
            calculationScheduler.start { try await asynchronousNthRoot(numerator, denominator, degree) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .radical(index: nil, radicand: radicand) = snapshot.expression[0],
           let argument = try? ExactCalculation.value(for: EditorSnapshot(expression: radicand, cursor: Cursor())) {
            let parts = argument.exact.split(separator: "/", omittingEmptySubsequences: false)
            do {
                if let asynchronousSquareRoot {
                    let numerator = String(parts[0])
                    let denominator = parts.count == 2 ? String(parts[1]) : "1"
                    scheduledRootExact = parts.count == 2 ? "√(" + argument.exact + ")" : "√" + argument.exact
                    calculationScheduler.start { try await asynchronousSquareRoot(numerator, denominator) }
                } else if parts.count == 2, let squareRootFraction {
                    let result = try squareRootFraction(String(parts[0]), String(parts[1]))
                    rootResult = (exact: "√(" + argument.exact + ")", decimal: result)
                } else if parts.count == 1, let squareRoot {
                    let result = try squareRoot(argument.exact)
                    rootResult = (exact: "√" + argument.exact, decimal: result)
                }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .log(base: base?, argument: argument) = snapshot.expression[0],
           (arbitraryLogarithm != nil || asynchronousArbitraryLogarithm != nil) {
            do {
                let baseValue = try ExactCalculation.value(
                    for: EditorSnapshot(expression: base, cursor: Cursor())
                )
                let argumentValue = try ExactCalculation.value(
                    for: EditorSnapshot(expression: argument, cursor: Cursor())
                )
                guard baseValue.exact != "0", baseValue.exact != "1",
                      !baseValue.exact.hasPrefix("-"),
                      argumentValue.exact != "0", !argumentValue.exact.hasPrefix("-") else {
                    throw ExactCalculation.Failure.undefined
                }
                let baseParts = baseValue.exact.split(separator: "/", omittingEmptySubsequences: false)
                let argumentParts = argumentValue.exact.split(separator: "/", omittingEmptySubsequences: false)
                let n = String(argumentParts[0]), d = argumentParts.count == 2 ? String(argumentParts[1]) : "1"
                let bn = String(baseParts[0]), bd = baseParts.count == 2 ? String(baseParts[1]) : "1"
                if let asynchronousArbitraryLogarithm {
                    scheduledApproximation = true
                    calculationScheduler.start { try await asynchronousArbitraryLogarithm(n, d, bn, bd) }
                } else if let arbitraryLogarithm {
                    approximateResult = try arbitraryLogarithm(n, d, bn, bd)
                }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1, (logarithm != nil || asynchronousLogarithm != nil) {
            let argumentNodes: [FormulaNode]?
            let base10: Bool
            switch snapshot.expression[0] {
            case let .log(base: nil, argument: argument):
                argumentNodes = argument
                base10 = false
            case let .function("log", argument, _):
                argumentNodes = argument
                base10 = true
            default:
                argumentNodes = nil
                base10 = false
            }
            if let argumentNodes {
                do {
                    let argument = try ExactCalculation.value(
                        for: EditorSnapshot(expression: argumentNodes, cursor: Cursor())
                    )
                    guard argument.exact != "0", !argument.exact.hasPrefix("-") else {
                        throw ExactCalculation.Failure.undefined
                    }
                    let parts = argument.exact.split(separator: "/", omittingEmptySubsequences: false)
                    let numerator = String(parts[0]), denominator = parts.count == 2 ? String(parts[1]) : "1"
                    if let asynchronousLogarithm {
                        scheduledApproximation = true
                        calculationScheduler.start { try await asynchronousLogarithm(numerator, denominator, base10) }
                    } else if let logarithm {
                        approximateResult = try logarithm(numerator, denominator, base10)
                    }
                } catch {
                    evaluation = .failure(error)
                }
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .function(name, argument, _) = snapshot.expression[0],
           ["sin", "cos", "tan", "asin", "acos", "atan"].contains(name),
           (trigonometric != nil || asynchronousTrigonometric != nil) {
            do {
                let value = try ExactCalculation.value(
                    for: EditorSnapshot(expression: argument, cursor: Cursor())
                )
                let parts = value.exact.split(separator: "/", omittingEmptySubsequences: false)
                if ["asin", "acos"].contains(name),
                   let numerator = Int64(parts[0]),
                   let denominator = Int64(parts.count == 2 ? String(parts[1]) : "1"),
                   numerator.magnitude > UInt64(denominator) {
                    throw ExactCalculation.Failure.undefined
                }
                if name == "tan", angleUnit == .deg, parts.count == 1,
                   let angle = Int64(parts[0]), angle % 180 == 90 || angle % 180 == -90 {
                    throw ExactCalculation.Failure.undefined
                }
                let numerator = String(parts[0])
                let denominator = parts.count == 2 ? String(parts[1]) : "1"
                let degrees = angleUnit == .deg
                if let asynchronousTrigonometric {
                    scheduledApproximation = true
                    calculationScheduler.start { try await asynchronousTrigonometric(name, numerator, denominator, degrees) }
                } else if let trigonometric {
                    approximateResult = try trigonometric(name, numerator, denominator, degrees)
                }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           snapshot.expression.count == 1,
           case let .function(name, argument, _) = snapshot.expression[0],
           ["sinh", "cosh", "tanh", "asinh", "acosh", "atanh"].contains(name),
           (hyperbolic != nil || asynchronousHyperbolic != nil) {
            do {
                let value = try ExactCalculation.value(
                    for: EditorSnapshot(expression: argument, cursor: Cursor())
                )
                let parts = value.exact.split(separator: "/", omittingEmptySubsequences: false)
                if let numerator = Int64(parts[0]),
                   let denominator = Int64(parts.count == 2 ? String(parts[1]) : "1") {
                    if name == "acosh", numerator < denominator {
                        throw ExactCalculation.Failure.undefined
                    }
                    if name == "atanh", numerator.magnitude >= UInt64(denominator) {
                        throw ExactCalculation.Failure.undefined
                    }
                }
                let numerator = String(parts[0])
                let denominator = parts.count == 2 ? String(parts[1]) : "1"
                if let asynchronousHyperbolic {
                    scheduledApproximation = true
                    calculationScheduler.start { try await asynchronousHyperbolic(name, numerator, denominator) }
                } else if let hyperbolic {
                    approximateResult = try hyperbolic(name, numerator, denominator)
                }
            } catch {
                evaluation = .failure(error)
            }
        }
        if case .failure(ExactCalculation.Failure.outOfRange) = evaluation,
           calculationScheduler.state == .idle, largeIntegerResult == nil,
           let asynchronousExactIntegerProgram,
           let program = try? ExactIntegerProgram.compile(snapshot) {
            scheduledIntegerProgram = true
            let decimalCalculator = asynchronousRatioDecimal
            calculationScheduler.start {
                let exact = try await asynchronousExactIntegerProgram(program)
                try Task<Never, Never>.checkCancellation()
                let parts = exact.split(separator: "/", omittingEmptySubsequences: false)
                if parts.count == 2, let decimalCalculator {
                    do {
                        let decimal = try await decimalCalculator(String(parts[0]), String(parts[1]))
                        try Task<Never, Never>.checkCancellation()
                        return exact + "\n" + decimal
                    } catch is CancellationError {
                        throw CancellationError()
                    } catch {
                        try Task<Never, Never>.checkCancellation()
                    }
                }
                return exact
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle,
           let degenerate = try? DegenerateLinearEquation.classify(snapshot) {
            calculationScheduler.start { degenerate.result }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, SameBaseExponentialEquation.isCandidate(snapshot) {
            calculationScheduler.start { try SameBaseExponentialEquation.solve(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, IntegerExponentialEquation.isCandidate(snapshot) {
            calculationScheduler.start { try IntegerExponentialEquation.solve(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, LinearAbsoluteEquation.isCandidate(snapshot) {
            calculationScheduler.start { try LinearAbsoluteEquation.solve(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, LinearSquareRootEquation.isCandidate(snapshot) {
            calculationScheduler.start { try LinearSquareRootEquation.solve(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, LinearRationalEquation.isCandidate(snapshot) {
            calculationScheduler.start { try LinearRationalEquation.solve(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, let asynchronousEquationSolver,
           let request = try? LinearEquationRequest.compile(snapshot) {
            calculationScheduler.start {
                let roots = try await asynchronousEquationSolver(request.expression, "x")
                try Task<Never, Never>.checkCancellation()
                return try request.verifiedResult(roots: roots)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, let asynchronousEquationSolver,
           let request = try? QuadraticEquationRequest.compile(snapshot) {
            calculationScheduler.start {
                let roots = try await asynchronousEquationSolver(request.expression, "x")
                try Task<Never, Never>.checkCancellation()
                return try request.verifiedResult(roots: roots)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, let asynchronousEquationSolver,
           let request = try? CubicEquationRequest.compile(snapshot) {
            calculationScheduler.start {
                let roots = try await asynchronousEquationSolver(request.expression, "x")
                try Task<Never, Never>.checkCancellation()
                return try request.verifiedResult(roots: roots)
            }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, NumericTrigonometricIntegral.supports(snapshot) {
            let degrees = angleUnit == .deg
            scheduledApproximation = true
            calculationScheduler.start { try NumericTrigonometricIntegral.evaluate(snapshot, degrees: degrees) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, NumericExponentialIntegral.isCandidate(snapshot) {
            scheduledApproximation = true
            calculationScheduler.start { try NumericExponentialIntegral.evaluate(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, snapshot.expression.count == 1,
           case .integral = snapshot.expression[0] {
            scheduledExactCalculus = true
            calculationScheduler.start { try PolynomialIntegral.evaluate(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, snapshot.expression.count == 1,
           case .sum = snapshot.expression[0] {
            scheduledExactCalculus = true
            calculationScheduler.start { try FiniteSum.evaluate(snapshot) }
        }
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation,
           calculationScheduler.state == .idle, let asynchronousDifferentiation,
           let request = try? SymbolicDerivativeRequest.compile(snapshot, degrees: angleUnit == .deg) {
            calculationScheduler.start { try await asynchronousDifferentiation(request.expression, request.variable) }
        }
        let mayUseApproximateProgram: Bool
        if case .failure(ExactCalculation.Failure.unsupported) = evaluation {
            mayUseApproximateProgram = true
        } else if case .failure(ExactCalculation.Failure.outOfRange) = evaluation {
            // Retain the exact path for expressions it can compile; only mixed
            // expressions outside that path may fall back to approximation.
            mayUseApproximateProgram = (try? ExactIntegerProgram.compile(snapshot)) == nil
        } else {
            mayUseApproximateProgram = false
        }
        if mayUseApproximateProgram,
           calculationScheduler.state == .idle, approximateResult == nil, rootResult == nil,
           let asynchronousApproximateProgram,
           let program = try? ApproximateProgram.compile(snapshot, degrees: angleUnit == .deg) {
            if let coefficient = try? ExactCalculation.piMultiple(for: snapshot) {
                if coefficient.exact == "0" {
                    evaluation = .success(coefficient)
                } else {
                    scheduledRootExact = coefficient.piMultipleExact
                    calculationScheduler.start { try await asynchronousApproximateProgram(program) }
                }
            } else {
                scheduledApproximation = true
                calculationScheduler.start { try await asynchronousApproximateProgram(program) }
            }
        }
        calculationResult = nil
        isShowingDecimal = false
    }

    private func roundedApproximation(_ value: String) -> String {
        let negative = value.hasPrefix("-")
        let unsigned = negative ? String(value.dropFirst()) : value
        let scientific = unsigned.lowercased().split(separator: "e", omittingEmptySubsequences: false)
        let explicitExponent = scientific.count == 2 ? (Int(scientific[1]) ?? 0) : 0
        let parts = scientific[0].split(separator: ".", omittingEmptySubsequences: false)
        let integerDigits = parts[0].count
        let allDigits = Array(scientific[0].utf8.filter { $0 != 46 })
        guard let first = allDigits.firstIndex(where: { $0 != 48 }) else { return "0" }

        var exponent = integerDigits + explicitExponent - first - 1
        var digits = Array(allDigits[first...])
        if digits.count > displayPrecision {
            let roundUp = digits[displayPrecision] >= 53
            digits.removeSubrange(displayPrecision...)
            if roundUp {
                var position = digits.count
                while position > 0, digits[position - 1] == 57 {
                    position -= 1
                    digits[position] = 48
                }
                if position == 0 {
                    digits[0] = 49
                    exponent += 1
                } else {
                    digits[position - 1] += 1
                }
            }
        }
        while digits.count > 1, digits.last == 48 { digits.removeLast() }

        var formatted: String
        if exponent >= -6 && exponent < displayPrecision {
            if exponent < 0 {
                formatted = "0." + String(repeating: "0", count: -exponent - 1)
                    + String(decoding: digits, as: UTF8.self)
            } else {
                let integerCount = exponent + 1
                if integerCount >= digits.count {
                    formatted = String(decoding: digits, as: UTF8.self)
                        + String(repeating: "0", count: integerCount - digits.count)
                } else {
                    digits.insert(46, at: integerCount)
                    formatted = String(decoding: digits, as: UTF8.self)
                }
            }
        } else {
            let fraction = digits.count > 1 ? "." + String(decoding: digits.dropFirst(), as: UTF8.self) : ""
            formatted = String(decoding: digits.prefix(1), as: UTF8.self) + fraction
                + "e" + (exponent >= 0 ? "+" : "") + String(exponent)
        }
        return negative ? "-" + formatted : formatted
    }

    private func containsAngleSensitiveFunction(_ nodes: [FormulaNode]) -> Bool {
        nodes.contains { node in
            switch node {
            case let .function(name, argument, _):
                return ["sin", "cos", "tan", "asin", "acos", "atan"].contains(name) || containsAngleSensitiveFunction(argument)
            case let .fraction(a, b), let .power(a, b): return containsAngleSensitiveFunction(a) || containsAngleSensitiveFunction(b)
            case let .radical(index, value): return containsAngleSensitiveFunction(index ?? []) || containsAngleSensitiveFunction(value)
            case let .log(base, argument): return containsAngleSensitiveFunction(base ?? []) || containsAngleSensitiveFunction(argument)
            case let .integral(a, b, c, _), let .sum(a, b, c): return containsAngleSensitiveFunction(a) || containsAngleSensitiveFunction(b) || containsAngleSensitiveFunction(c)
            case let .derivative(_, body), let .paren(body, _), let .abs(body, _): return containsAngleSensitiveFunction(body)
            case .number, .variable, .operatorSymbol: return false
            }
        }
    }

    private func containsVariable(_ nodes: [FormulaNode]) -> Bool {
        nodes.contains { node in
            switch node {
            case .variable: return true
            case let .fraction(a, b), let .power(a, b):
                return containsVariable(a) || containsVariable(b)
            case let .radical(index, radicand):
                return containsVariable(index ?? []) || containsVariable(radicand)
            case let .log(base, argument):
                return containsVariable(base ?? []) || containsVariable(argument)
            case let .integral(lower, upper, body, _), let .sum(lower, upper, body):
                return containsVariable(lower) || containsVariable(upper) || containsVariable(body)
            case let .derivative(_, body), let .function(_, body, _),
                 let .paren(body, _), let .abs(body, _):
                return containsVariable(body)
            case .number, .operatorSymbol: return false
            }
        }
    }

    private func containsDerivative(_ nodes: [FormulaNode]) -> Bool {
        nodes.contains { node in
            switch node {
            case .derivative: return true
            case let .fraction(a, b), let .power(a, b): return containsDerivative(a) || containsDerivative(b)
            case let .radical(index, radicand): return containsDerivative(index ?? []) || containsDerivative(radicand)
            case let .log(base, argument): return containsDerivative(base ?? []) || containsDerivative(argument)
            case let .integral(lower, upper, body, _), let .sum(lower, upper, body):
                return containsDerivative(lower) || containsDerivative(upper) || containsDerivative(body)
            case let .function(_, body, _), let .paren(body, _), let .abs(body, _): return containsDerivative(body)
            case .number, .variable, .operatorSymbol: return false
            }
        }
    }

    private func calculationFailureText(_ error: (any Error)?) -> String {
        switch error as? ExactCalculation.Failure {
        case .divisionByZero: return "分母不能为零"
        case .undefined: return "超出实数定义域"
        case .outOfRange: return "计算超出范围"
        case .unsupported: return "暂不支持此算式"
        default: return "无法计算"
        }
    }

    /// Verify a single new-equation root against its original expression before
    /// reusing it as a number, including when reading persisted history.
    private static func reusableNewEquationAnswer(result: String, snapshot: EditorSnapshot) -> String? {
        guard result.hasPrefix("x = ") else { return nil }
        let root = String(result.dropFirst(4))
        guard CalculationVariableStore.validExactValue(root) else { return nil }
        let verified: String?
        if LinearRationalEquation.isCandidate(snapshot) { verified = try? LinearRationalEquation.solve(snapshot) }
        else if LinearSquareRootEquation.isCandidate(snapshot) { verified = try? LinearSquareRootEquation.solve(snapshot) }
        else if LinearAbsoluteEquation.isCandidate(snapshot) { verified = try? LinearAbsoluteEquation.solve(snapshot) }
        else if IntegerExponentialEquation.isCandidate(snapshot) { verified = try? IntegerExponentialEquation.solve(snapshot) }
        else if SameBaseExponentialEquation.isCandidate(snapshot) { verified = try? SameBaseExponentialEquation.solve(snapshot) }
        else { return nil }
        return verified == result ? root : nil
    }

    private static func reusableAnswer(result: String, snapshot: EditorSnapshot) -> String {
        if let equation = try? LinearEquationRequest.compile(snapshot), result == "x = \(equation.root)" {
            return equation.root
        }
        if let equation = try? QuadraticEquationRequest.compile(snapshot), equation.roots.count == 1,
           let root = equation.roots.first, result == "x = \(root)" {
            return root
        }
        if let equation = try? CubicEquationRequest.compile(snapshot), equation.roots.count == 1,
           let root = equation.roots.first, CalculationVariableStore.validExactValue(root),
           let expected = try? equation.verifiedResult(roots: equation.roots), result == expected {
            return root
        }
        return reusableNewEquationAnswer(result: result, snapshot: snapshot) ?? result
    }

    private func recordHistory() {
        guard let result = calculationResult else { return }
        let candidate = approximateSubmitted ? approximateResult :
            (rootSubmitted && exactOperand(result) == nil ? rootResult?.decimal : nil)
        let approximation = candidate.flatMap { ApproximateLiteral($0) == nil ? nil : $0 }
        let answer = Self.reusableAnswer(result: result, snapshot: graphSnapshot)
        guard historyStore != nil else { lastAnswer = answer; lastAnswerApproximation = approximation; return }
        let entry = CalculationHistoryEntry(snapshot: snapshot,
            formulaText: AbsorbTransition.plainText(for: snapshot.expression), result: result,
            angleUnit: angleUnit.rawValue, displayPrecision: displayPrecision,
            variableBindings: restoredVariableBindings ?? variableValues, approximateValue: approximation)
        pendingHistory.append(PendingHistory(entry: entry, answer: answer, approximation: approximation))
        _ = flushPendingHistory()
    }

    /// Retries in submission order, reusing identifiers so uncertain writes remain idempotent.
    @discardableResult
    public func retryPendingHistorySaves() -> Bool {
        let succeeded = flushPendingHistory()
        onStateChange?()
        return succeeded
    }

    private func flushPendingHistory() -> Bool {
        guard let historyStore else { return pendingHistory.isEmpty }
        var savedAny = false
        if pendingHistory.isEmpty, hasDurableHistoryRecoveryFailure,
           let journaled = historyStore as? any RecoverableHistoryAccess {
            do {
                try journaled.recover()
            } catch {
                var refreshFailed = false
                do { try refreshLastAnswer(from: journaled) }
                catch { refreshFailed = true }
                historyRevision &+= 1
                updateHistoryError(refreshFailed ? "历史读取失败" : nil)
                return false
            }
            historyRevision &+= 1
            do {
                try refreshLastAnswer(from: journaled)
                hasDurableHistoryRecoveryFailure = false
            } catch {
                updateHistoryError("历史读取失败")
                return false
            }
        }
        while let pending = pendingHistory.first {
            do {
                try historyStore.append(pending.entry)
                historyRevision &+= 1
                hasDurableHistoryRecoveryFailure = false
                lastAnswer = pending.answer
                lastAnswerApproximation = pending.approximation
                pendingHistory.removeFirst()
                savedAny = true
            } catch {
                var refreshFailed = false
                if savedAny || historyStore is any RecoverableHistoryAccess {
                    do { try refreshLastAnswer(from: historyStore) }
                    catch { refreshFailed = true }
                }
                if historyStore is any RecoverableHistoryAccess {
                    hasDurableHistoryRecoveryFailure = true
                    historyRevision &+= 1
                }
                updateHistoryError(refreshFailed ? "历史读取失败" : nil)
                return false
            }
        }
        if savedAny {
            do { try refreshLastAnswer(from: historyStore) }
            catch { updateHistoryError("历史读取失败"); return true }
        }
        updateHistoryError(nil)
        return true
    }

    private func exactOperand(_ text: String) -> FormulaNode? {
        guard CalculationVariableStore.validExactValue(text) else { return nil }
        let negative = text.hasPrefix("-")
        let unsigned = negative ? String(text.dropFirst()) : text
        let parts = unsigned.split(separator: "/", omittingEmptySubsequences: false)
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        let content: [FormulaNode] = negative ? [.operatorSymbol("-"), value] : [value]
        return .paren(content, close: .real)
    }

    private func approximateOperand(_ text: String) -> FormulaNode? {
        guard let literal = ApproximateLiteral(text) else { return nil }
        var nodes: [FormulaNode] = literal.negative ? [.operatorSymbol("-")] : []
        nodes.append(.number(literal.mantissa))
        if literal.exponent != 0 {
            let exponent: [FormulaNode] = literal.exponent < 0 ?
                [.operatorSymbol("-"), .number(String(literal.exponent.magnitude))] : [.number(String(literal.exponent))]
            nodes += [.operatorSymbol("*"), .power([.number("10")], exponent)]
        }
        return .function("approx", nodes, close: .real)
    }

    private func exactPiOperand(_ text: String) -> FormulaNode? {
        let parts = text.split(separator: "π", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let numerator = parts[0].isEmpty ? "1" : (parts[0] == "-" ? "-1" : String(parts[0]))
        let suffix = String(parts[1])
        guard suffix.isEmpty || suffix.hasPrefix("/") else { return nil }
        guard let coefficient = exactOperand(numerator + suffix),
              let value = try? ExactCalculation.value(for: EditorSnapshot(expression: [coefficient], cursor: Cursor())),
              value.piMultipleExact == text else { return nil }
        return .paren([coefficient, .variable("pi")], close: .real)
    }

    private func preparePiDecimal(_ exact: String) {
        guard let calculate = asynchronousApproximateProgram, let operand = exactPiOperand(exact),
              let program = try? ApproximateProgram.compile(EditorSnapshot(expression: [operand], cursor: Cursor())) else { return }
        piDecimalScheduler.onStateChange = { [weak self] state in
            guard case let .success(decimal) = state, ApproximateLiteral(decimal) != nil, let self,
                  self.calculationResult == exact, self.largeIntegerResult == exact else { return }
            self.rootResult = (exact: exact, decimal: decimal)
            self.rootSubmitted = true
            self.largeIntegerResult = nil
            if self.lastAnswer == exact { self.lastAnswerApproximation = decimal }
            self.onStateChange?()
        }
        piDecimalScheduler.start { try await calculate(program) }
    }

    private func variableOperand(_ text: String) -> FormulaNode? {
        if text.hasPrefix("≈") { return approximateOperand(String(text.dropFirst())) }
        return exactOperand(text)
    }

    private func insertAnswer() {
        guard let text = lastAnswer else { answerError = "暂无可用的 ANS"; return }
        guard let operand = exactOperand(text) ?? exactPiOperand(text) ?? lastAnswerApproximation.flatMap({ approximateOperand($0) }) else {
            answerError = "此结果暂不支持 ANS"; return
        }
        restoredVariableBindings = nil
        editor.insertOperand(operand)
        answerError = nil
        refreshCalculation(for: editor.snapshot)
    }

    /// Substitution affects evaluation only; editor and history retain the original symbols.
    private func resolvedSnapshot(_ original: EditorSnapshot, bindings explicitBindings: [String: String]? = nil) -> EditorSnapshot {
        func resolve(_ nodes: [FormulaNode], bindings: [String: String]) -> [FormulaNode] {
            nodes.map { node in
                switch node {
                case let .variable(name):
                    guard let text = bindings[name], let operand = variableOperand(text) else { return node }
                    return operand
                case let .fraction(a, b): return .fraction(resolve(a, bindings: bindings), resolve(b, bindings: bindings))
                case let .power(a, b): return .power(resolve(a, bindings: bindings), resolve(b, bindings: bindings))
                case let .radical(index, radicand):
                    return .radical(index: index.map { resolve($0, bindings: bindings) }, radicand: resolve(radicand, bindings: bindings))
                case let .log(base, argument):
                    return .log(base: base.map { resolve($0, bindings: bindings) }, argument: resolve(argument, bindings: bindings))
                case let .function(name, argument, close): return .function(name, resolve(argument, bindings: bindings), close: close)
                case let .paren(content, close): return .paren(resolve(content, bindings: bindings), close: close)
                case let .abs(content, close): return .abs(resolve(content, bindings: bindings), close: close)
                case let .integral(lower, upper, body, variable):
                    var bodyBindings = bindings
                    bodyBindings.removeValue(forKey: variable)
                    return .integral(lower: resolve(lower, bindings: bindings), upper: resolve(upper, bindings: bindings), body: resolve(body, bindings: bodyBindings), variable: variable)
                case let .sum(lower, upper, body):
                    return .sum(lower: resolve(lower, bindings: bindings), upper: resolve(upper, bindings: bindings), body: resolve(body, bindings: bindings))
                case let .derivative(variable, body):
                    var bodyBindings = bindings
                    bodyBindings.removeValue(forKey: variable)
                    return .derivative(variable: variable, body: resolve(body, bindings: bodyBindings))
                case .number, .operatorSymbol: return node
                }
            }
        }
        return EditorSnapshot(expression: resolve(original.expression, bindings: explicitBindings ?? restoredVariableBindings ?? variableValues), cursor: original.cursor)
    }

    private func performVariableAction(_ action: VariableAction, name: String) {
        do {
            switch action {
            case .store:
                let value: String
                if let exact = lastAnswer, exactOperand(exact) != nil { value = exact }
                else if let approximate = lastAnswerApproximation, ApproximateLiteral(approximate) != nil { value = "≈" + approximate }
                else { variableMessage = "没有可保存的结果"; return }
                try variableStore?.set(name, value: value)
                variableValues[name] = value
                restoredVariableBindings = nil
                variableMessage = "已保存 \(name)"
                if !diagnostics.contains(where: { $0.kind == .tooComplex }) && containsVariable(snapshot.expression) { refreshCalculation(for: snapshot) }
            case .clear:
                try variableStore?.clear(name)
                variableValues.removeValue(forKey: name)
                restoredVariableBindings = nil
                variableMessage = "已清除 \(name)"
                if !diagnostics.contains(where: { $0.kind == .tooComplex }) && containsVariable(snapshot.expression) { refreshCalculation(for: snapshot) }
            case .recall:
                if let variableStore { variableValues = try variableStore.load() }
                guard let value = variableValues[name], let operand = variableOperand(value) else {
                    variableMessage = "变量 \(name) 尚未设置"; return
                }
                restoredVariableBindings = nil
                editor.insertOperand(operand)
                refreshCalculation(for: editor.snapshot)
                variableMessage = nil
            }
        } catch { variableMessage = "变量存储或读取失败" }
    }

    /// Call after another component changes the history store. This does not
    /// start synchronization or flush pending local saves.
    @discardableResult
    public func refreshExternalHistory() -> Bool {
        guard let historyStore else { return false }
        do {
            try refreshLastAnswer(from: historyStore)
            historyRevision &+= 1
            updateHistoryError(nil)
            onStateChange?()
            return true
        } catch {
            updateHistoryError("历史读取失败")
            onStateChange?()
            return false
        }
    }

    public func historySearch(_ query: String) -> [CalculationHistoryEntry] {
        guard let historyStore else { return [] }
        do {
            var entries = try historyStore.search(query)
            if !query.allSatisfy(\.isWhitespace) {
                let stored = Set(entries.map(\.id))
                entries = try historyStore.search("").filter {
                    stored.contains($0.id) || HistoryEntryText.shows($0, matching: query)
                }
            }
            hasHistorySearchFailure = false
            updateHistoryError(nil)
            return entries
        } catch {
            hasHistorySearchFailure = true
            updateHistoryError("历史读取失败")
            return []
        }
    }

    public func recentHistory(limit: Int) -> [CalculationHistoryEntry] {
        guard limit > 0, let historyStore, let entries = try? historyStore.search("") else { return [] }
        return Array(entries.prefix(limit))
    }

    @discardableResult
    public func deleteHistory(id: UUID) -> Bool {
        guard let historyStore else { return false }
        do {
            try historyStore.delete(id: id)
            historyRevision &+= 1
            pendingHistory.removeAll { $0.entry.id == id }
            updateHistoryError(nil)
            onStateChange?()
            return true
        }
        catch {
            if let journaled = historyStore as? any RecoverableHistoryAccess {
                hasDurableHistoryRecoveryFailure = true
                historyRevision &+= 1
                if (try? journaled.hasRecordedDeletion(id: id)) == true {
                    pendingHistory.removeAll { $0.entry.id == id }
                }
            }
            updateHistoryError("历史删除失败"); onStateChange?(); return false
        }
    }

    public func restoreHistory(_ entry: CalculationHistoryEntry) {
        guard CalculationHistoryStore.validBindings(entry.variableBindings) else {
            updateHistoryError("历史变量值无效")
            onStateChange?()
            return
        }
        restoredVariableBindings = entry.variableBindings
        animator.cancel()
        calculationScheduler.cancel()
        editor.replaceExpression(entry.snapshot.expression)
        angleUnit = AngleUnit(rawValue: entry.angleUnit) ?? .deg
        if ExactCalculation.Value.displayPrecisionRange.contains(entry.displayPrecision) {
            displayPrecision = entry.displayPrecision
        }
        refreshCalculation(for: editor.snapshot)
        onStateChange?()
    }

    private func updateHistoryError(_ detail: String?) {
        let readFailure = needsHistoryReadRetry || detail == "历史读取失败"
        historyError = ([pendingHistory.isEmpty ? nil : "历史保存失败", hasDurableHistoryRecoveryFailure ? "历史恢复失败" : nil,
                         readFailure ? "历史读取失败" : nil, detail == "历史读取失败" ? nil : detail].compactMap { $0 }).joined(separator: "；")
        if historyError?.isEmpty == true { historyError = nil }
    }

    private func refreshLastAnswer(from store: any CalculationHistoryAccess) throws {
        let latest: CalculationHistoryEntry?
        do {
            latest = try store.load().first
            hasUnrefreshedHistoryAnswer = false
        } catch {
            hasUnrefreshedHistoryAnswer = true
            throw error
        }
        lastAnswer = latest.map { entry in
            let valid = !FormulaValidator.validate(entry.snapshot).contains { $0.kind == .tooComplex }
            let resolved = valid ? resolvedSnapshot(entry.snapshot, bindings: entry.variableBindings ?? [:]) : entry.snapshot
            return Self.reusableAnswer(result: entry.result, snapshot: resolved)
        }
        lastAnswerApproximation = latest?.approximateValue
    }

    public func locateFirstDiagnostic() {
        guard let diagnostic = diagnostics.first else { return }
        _ = moveCursor(to: diagnostic.cursor)
    }

    private func editorByFillingMissingOperand() -> MathEditor? {
        guard !animator.isAnimating, let diagnostic = diagnostics.first,
              diagnostic.kind == .missingOperand else { return nil }
        var candidate = editor
        guard candidate.insertOperand(.number("1"), at: diagnostic.cursor) else { return nil }
        let updated = FormulaValidator.validate(candidate.snapshot, degrees: angleUnit == .deg,
                                                bindings: variableValues)
        guard updated.filter(\.blocksCalculation).count < diagnostics.filter(\.blocksCalculation).count else { return nil }
        for item in updated where item.blocksCalculation && item.kind != .missingOperand {
            let previousCount = diagnostics.filter { $0.blocksCalculation && $0.kind == item.kind }.count
            let updatedCount = updated.filter { $0.blocksCalculation && $0.kind == item.kind }.count
            guard updatedCount <= previousCount else { return nil }
        }
        return candidate
    }

    public var canFillMissingOperandWithOne: Bool { editorByFillingMissingOperand() != nil }

    /// Applies an explicitly chosen value as one undoable edit.
    public func fillMissingOperandWithOne() {
        guard let candidate = editorByFillingMissingOperand() else { return }
        editor = candidate
        answerError = nil
        restoredVariableBindings = nil
        refreshCalculation(for: editor.snapshot)
        onStateChange?()
    }

    public func cancelCalculation() {
        piDecimalScheduler.cancel()
        pendingCalculationSubmission = false
        calculationScheduler.cancel()
        calculationResult = nil
        onStateChange?()
    }

    /// A symbolic expression can still use equals to enter a relation.
    private func submitCalculation() -> Bool {
        if let diagnostic = diagnostics.first(where: \.blocksCalculation) {
            calculationResult = diagnostic.message
            return true
        }
        if calculationScheduler.state == .working || calculationScheduler.state == .loading {
            pendingCalculationSubmission = true
            return true
        }
        if calculationScheduler.state == .timedOut {
            calculationResult = "计算超时"
            return true
        }
        if calculationScheduler.state == .failure {
            calculationResult = calculationFailureText(calculationScheduler.failure)
            return true
        }
        if let approximateResult {
            approximateSubmitted = true
            calculationResult = "≈" + roundedApproximation(approximateResult)
            recordHistory()
            return true
        }
        if let largeIntegerResult {
            isShowingDecimal = false
            calculationResult = largeIntegerResult
            recordHistory()
            if scheduledExactCalculus { preparePiDecimal(largeIntegerResult) }
            return true
        }
        if let rootResult {
            rootSubmitted = true
            isShowingDecimal = false
            calculationResult = rootResult.exact
            recordHistory()
            return true
        }
        guard let evaluation else { return true }
        do {
            let value = try evaluation.get()
            submittedValue = value
            isShowingDecimal = false
            calculationResult = value.exact
            recordHistory()
        } catch {
            switch error as? ExactCalculation.Failure {
            case .incomplete: calculationResult = "请补齐算式"
            case .divisionByZero: calculationResult = "分母不能为零"
            case .undefined: calculationResult = "超出实数定义域"
            case .outOfRange: calculationResult = "计算超出范围"
            case .unsupported:
                if containsDerivative(snapshot.expression) {
                    calculationResult = "暂不支持此算式"
                    return true
                }
                if snapshot.expression.contains(.operatorSymbol("=")) {
                    calculationResult = "暂不支持此方程"
                    return true
                }
                if containsVariable(resolvedSnapshot(snapshot).expression) { return false }
                calculationResult = "暂不支持此算式"
            case nil: calculationResult = "无法计算"
            }
        }
        return true
    }
}
