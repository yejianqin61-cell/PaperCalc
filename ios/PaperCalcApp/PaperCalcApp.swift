import SwiftUI
import Foundation
import PaperCalcUI
import MathSolverCore
import MathEditorCore

@main
struct PaperCalcApp: App {
    private let launchOptions: PresentationLaunchOptions

    init() {
        let options = PresentationLaunchOptions(arguments: CommandLine.arguments)
        self.launchOptions = options
        if options.isCleanPresentation {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            PresentationLaunchOptions.resetCleanState(applicationSupportDirectory: support)
        }
    }

    private func makeHistoryStore() -> any CalculationHistoryAccess {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return UnavailableHistoryStore()
        }
        let folder = support.appendingPathComponent("PaperCalc", isDirectory: true)
        return RetryableLocalHistoryStore(
            historyURL: folder.appendingPathComponent("history.json"),
            journalURL: folder.appendingPathComponent("pending-history.json")
        )
    }

    var body: some Scene {
        WindowGroup {
            CalculatorScreen(
                forcesDarkAppearance: launchOptions.forcesDarkAppearance,
                asynchronousSquareRoot: { try CalcEngine.squareRoot(numerator: $0, denominator: $1) },
                asynchronousNthRoot: { try CalcEngine.nthRoot(numerator: $0, denominator: $1, index: $2) },
                asynchronousRatioDecimal: { try CalcEngine.integerRatioDecimal(numerator: $0, denominator: $1) },
                asynchronousExactIntegerProgram: { program in
                    do { return try CalcEngine.exactIntegerOrRatioProgram(program) }
                    catch CalcEngine.CalculationError.divisionByZero { throw ExactCalculation.Failure.divisionByZero }
                    catch CalcEngine.CalculationError.undefined { throw ExactCalculation.Failure.undefined }
                    catch CalcEngine.CalculationError.outOfRange { throw ExactCalculation.Failure.outOfRange }
                    catch CalcEngine.CalculationError.nonIntegerResult { throw ExactCalculation.Failure.unsupported }
                },
                asynchronousDifferentiation: { expression, variable in
                    try SymEngineDifferentiator.differentiate(expression, variable: variable)
                },
                asynchronousExpansion: { expression in
                    try SymEngineExpander.expand(expression)
                },
                asynchronousEquationSolver: { expression, variable in
                    try SymEnginePolynomialSolver.solveRealPolynomial(expression, variable: variable)
                },
                asynchronousApproximateProgram: { program in
                    do { return try CalcEngine.approximateProgram(program) }
                    catch CalcEngine.CalculationError.divisionByZero { throw ExactCalculation.Failure.divisionByZero }
                    catch CalcEngine.CalculationError.undefined { throw ExactCalculation.Failure.undefined }
                    catch CalcEngine.CalculationError.outOfRange { throw ExactCalculation.Failure.outOfRange }
                },
                asynchronousFactorial: { try CalcEngine.factorial($0) },
                asynchronousCombinatorial: { try CalcEngine.combinatorial(n: $0, r: $1, combination: $2) },
                asynchronousTrigonometric: {
                    let function: CalcEngine.TrigonometricFunction
                    switch $0 {
                    case "sin": function = .sin
                    case "cos": function = .cos
                    case "tan": function = .tan
                    case "asin": function = .asin
                    case "acos": function = .acos
                    default: function = .atan
                    }
                    return try CalcEngine.trigonometric(function, numerator: $1, denominator: $2, degrees: $3)
                },
                asynchronousHyperbolic: {
                    let function: CalcEngine.HyperbolicFunction
                    switch $0 {
                    case "sinh": function = .sinh
                    case "cosh": function = .cosh
                    case "tanh": function = .tanh
                    case "asinh": function = .asinh
                    case "acosh": function = .acosh
                    default: function = .atanh
                    }
                    return try CalcEngine.hyperbolic(function, numerator: $1, denominator: $2)
                },
                asynchronousExponential: { try CalcEngine.exponential(base10: $0, numerator: $1, denominator: $2) },
                asynchronousRationalPower: { try CalcEngine.rationalPower(baseNumerator: $0, baseDenominator: $1, exponentNumerator: $2, exponentDenominator: $3) },
                asynchronousIntegerPower: { try CalcEngine.integerPower(base: $0, exponent: $1) },
                asynchronousLogarithm: { try CalcEngine.logarithm(numerator: $0, denominator: $1, base10: $2) },
                asynchronousArbitraryLogarithm: {
                    try CalcEngine.logarithm(numerator: $0, denominator: $1,
                                             baseNumerator: $2, baseDenominator: $3)
                },
                historyStore: makeHistoryStore(),
                variableStore: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first.map {
                    CalculationVariableStore(fileURL: $0.appendingPathComponent("PaperCalc", isDirectory: true)
                        .appendingPathComponent("variables.json"))
                }
            )
                .safeAreaInset(edge: .top, spacing: 0) {
                    if launchOptions.showsEngineProbe { EngineProbeView() }
                }
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 800)
        #endif
    }
}
