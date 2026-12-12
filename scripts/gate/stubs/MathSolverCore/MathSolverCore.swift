import Foundation

public enum CalcEngine {
    public enum CalculationError: Error, Equatable {
        case invalidPrecision
        case invalidFactorial
        case invalidDecimal
        case divisionByZero
        case undefined
        case outOfRange
        case nonIntegerResult
        case arithmeticFailure(Int32)
        case outputBufferTooSmall
    }
    public enum HyperbolicFunction {
        case sinh
        case cosh
        case tanh
        case asinh
        case acosh
        case atanh
    }
    public enum TrigonometricFunction {
        case sin
        case cos
        case tan
        case asin
        case acos
        case atan
    }
    public static func exactIntegerProgram(_ program: String) throws -> String { fatalError() }
    public static func exactIntegerOrRatioProgram(_ program: String) throws -> String { fatalError() }
    public static func integerRatioDecimal(numerator: String, denominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func exponential(base10: Bool, numerator: String, denominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func hyperbolic(_ function: HyperbolicFunction, numerator: String, denominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func trigonometric(_ function: TrigonometricFunction, numerator: String, denominator: String, degrees: Bool, precision: Int = 40) throws -> String { fatalError() }
    public static func logarithm(numerator: String, denominator: String, baseNumerator: String, baseDenominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func logarithm(numerator: String, denominator: String, base10: Bool, precision: Int = 40) throws -> String { fatalError() }
    public static func combinatorial(n: Int, r: Int, combination: Bool) throws -> String { fatalError() }
    public static func approximateProgram(_ program: String, precision: Int = 40) throws -> String { fatalError() }
    public static func integerPower(base: String, exponent: Int) throws -> String { fatalError() }
    public static func rationalPower(baseNumerator: String, baseDenominator: String, exponentNumerator: String, exponentDenominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func nthRoot(numerator: String, denominator: String, index: Int64, precision: Int = 40) throws -> String { fatalError() }
    public static func factorial(_ value: Int) throws -> String { fatalError() }
    public static func squareRoot(numerator: String, denominator: String, precision: Int = 40) throws -> String { fatalError() }
    public static func squareRoot(_ value: String, precision: Int = 40) throws -> String { fatalError() }
    public static func power(base: String, exponent: String, precision: Int = 40) throws -> String { fatalError() }
}

public enum SymEngineDifferentiator {
    public enum DifferentiationError: Error, Equatable {
        case invalidInput
        case outputBufferTooSmall
        case symEngine(Int32)
    }
    public static func differentiate(_ expression: String, variable: String = "x", order: Int = 1) throws -> String { fatalError() }
}

public enum SymEngineExpander {
    public enum ExpansionError: Error, Equatable {
        case invalidInput
        case outputBufferTooSmall
        case symEngine(Int32)
    }
    public static func expand(_ expression: String) throws -> String { fatalError() }
}

public enum SymEnginePolynomialSolver {
    public enum SolverError: Error, Equatable {
        case symEngine(Int32)
        case outputBufferTooSmall
    }
    public static func solveRealPolynomial(_ expression: String, variable: String = "x") throws -> [String] { fatalError() }
}
