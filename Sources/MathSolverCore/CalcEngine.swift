import Foundation
import LibBFBridge

public enum CalcEngine {
    static let nativeCancellationCheck: @convention(c) (UnsafeMutableRawPointer?) -> Int32 = { _ in
        Task<Never, Never>.isCancelled ? 1 : 0
    }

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

    public static func exactIntegerProgram(_ program: String) throws -> String {
        var output = [CChar](repeating: 0, count: 24000)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            program.withCString { papercalc_libbf_integer_program_cancellable($0, buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil) }
        }
        if status == -9 { throw CancellationError() }
        try Task<Never, Never>.checkCancellation()
        switch status {
        case 0: return String(cString: output)
        case -2: throw CalculationError.invalidDecimal
        case -4: throw CalculationError.outputBufferTooSmall
        case -5: throw CalculationError.divisionByZero
        case -6: throw CalculationError.undefined
        case -7: throw CalculationError.outOfRange
        case -8: throw CalculationError.nonIntegerResult
        default: throw CalculationError.arithmeticFailure(status)
        }
    }

    /// Rewrites rational arithmetic into bounded exact integer programs.
    public static func exactIntegerOrRatioProgram(_ program: String) throws -> String {
        try Task<Never, Never>.checkCancellation()
        do { return try exactIntegerProgram(program) }
        catch let error as CalculationError where error == .nonIntegerResult ||
            (error == .undefined && program.split(separator: ",").contains("P")) {
            let tokens = program.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard tokens.count <= 512, program.utf8.count <= 8192 else { throw CalculationError.nonIntegerResult }
            typealias RatioProgram = (numerator: [String], denominator: [String])
            let one = ["#1"]
            var stack: [RatioProgram] = []
            var divisors: [[String]] = []
            func checkedInteger(_ value: RatioProgram, nonInteger: CalculationError) throws -> [String] {
                for divisor in divisors {
                    let text = try exactIntegerProgram(divisor.joined(separator: ","))
                    guard text != "0", text != "-0" else { throw CalculationError.divisionByZero }
                }
                if value.denominator == one { return value.numerator }
                let result = value.numerator + value.denominator + ["/"]
                guard result.count <= 512, result.joined(separator: ",").utf8.count <= 8192 else {
                    throw CalculationError.outOfRange
                }
                do { _ = try exactIntegerProgram(result.joined(separator: ",")) }
                catch CalculationError.nonIntegerResult { throw nonInteger }
                return result
            }
            for token in tokens {
                try Task<Never, Never>.checkCancellation()
                if token.hasPrefix("#"), token.count > 1 {
                    stack.append(([token], one))
                } else if ["N", "A", "F"].contains(token), let value = stack.popLast() {
                    if token == "F" {
                        stack.append((try checkedInteger(value, nonInteger: .undefined) + [token], one))
                    } else {
                        let denominator = token == "A" && value.denominator != one ? value.denominator + ["A"] : value.denominator
                        stack.append((value.numerator + [token], denominator))
                    }
                } else if ["+", "-", "*", "/", "P", "K", "Q", "M"].contains(token),
                          let right = stack.popLast(), let left = stack.popLast() {
                    let result: RatioProgram
                    if left.denominator == one && right.denominator == one && token != "/" && token != "P" {
                        result = (left.numerator + right.numerator + [token], one)
                    } else {
                        switch token {
                        case "+", "-":
                            let top = left.numerator + right.denominator + ["*"] + right.numerator + left.denominator + ["*", token]
                            result = (top, left.denominator + right.denominator + ["*"])
                        case "*":
                            result = (left.numerator + right.numerator + ["*"], left.denominator + right.denominator + ["*"])
                        case "/":
                            divisors.append(right.numerator)
                            result = (left.numerator + right.denominator + ["*"], left.denominator + right.numerator + ["*"])
                        case "K", "Q", "M":
                            let a = try checkedInteger(left, nonInteger: .undefined)
                            let b = try checkedInteger(right, nonInteger: .undefined)
                            result = (a + b + [token], one)
                        case "P":
                            let integerExponent = try checkedInteger(right, nonInteger: .nonIntegerResult)
                            let exponentText = try exactIntegerProgram(integerExponent.joined(separator: ","))
                            guard let exponent = Int(exponentText), (-1000...1000).contains(exponent) else {
                                throw CalculationError.outOfRange
                            }
                            let power = ["#" + String(exponent.magnitude), "P"]
                            if exponent < 0 {
                                divisors.append(left.numerator)
                                result = (left.denominator + power, left.numerator + power)
                            } else {
                                result = (left.numerator + power, left.denominator + power)
                            }
                        default: throw CalculationError.nonIntegerResult
                        }
                    }
                    guard result.numerator.count <= 512, result.denominator.count <= 512,
                          result.numerator.joined(separator: ",").utf8.count <= 8192,
                          result.denominator.joined(separator: ",").utf8.count <= 8192 else { throw CalculationError.outOfRange }
                    stack.append(result)
                } else { throw CalculationError.nonIntegerResult }
                guard stack.count <= 128, let top = stack.last,
                      top.numerator.count <= 512, top.denominator.count <= 512,
                      top.numerator.joined(separator: ",").utf8.count <= 8192,
                      top.denominator.joined(separator: ",").utf8.count <= 8192 else {
                    throw CalculationError.outOfRange
                }
            }
            guard stack.count == 1, let result = stack.first else { throw CalculationError.nonIntegerResult }
            for divisor in divisors {
                let value = try exactIntegerProgram(divisor.joined(separator: ","))
                guard value != "0", value != "-0" else { throw CalculationError.divisionByZero }
            }
            let denominator = try exactIntegerProgram(result.denominator.joined(separator: ","))
            guard denominator != "0", denominator != "-0" else { throw CalculationError.divisionByZero }
            let numerator = try exactIntegerProgram(result.numerator.joined(separator: ","))
            var output = [CChar](repeating: 0, count: 40000)
            let status = output.withUnsafeMutableBufferPointer { buffer in
                numerator.withCString { top in
                    denominator.withCString { bottom in
                        papercalc_libbf_integer_ratio_cancellable(top, bottom, buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil)
                    }
                }
            }
            if status == -9 { throw CancellationError() }
            try Task<Never, Never>.checkCancellation()
            switch status {
            case 0: return String(cString: output)
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            case -5: throw CalculationError.divisionByZero
            case -7: throw CalculationError.outOfRange
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
    }

    public static func integerRatioDecimal(numerator: String, denominator: String, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_integer_ratio_decimal(top, bottom, UInt32(precision), buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        switch status {
        case 0: return String(cString: output)
        case -2: throw CalculationError.invalidDecimal
        case -4: throw CalculationError.outputBufferTooSmall
        case -5: throw CalculationError.divisionByZero
        case -7: throw CalculationError.outOfRange
        default: throw CalculationError.arithmeticFailure(status)
        }
    }

    public static func exponential(base10: Bool, numerator: String, denominator: String,
                                   precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_exponential(base10 ? 1 : 0, top, bottom, UInt32(precision),
                                                buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public enum HyperbolicFunction {
        case sinh
        case cosh
        case tanh
        case asinh
        case acosh
        case atanh
    }

    public static func hyperbolic(_ function: HyperbolicFunction,
                                  numerator: String, denominator: String,
                                  precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        let operation: Int32
        switch function {
        case .sinh: operation = 0
        case .cosh: operation = 1
        case .tanh: operation = 2
        case .asinh: operation = 3
        case .acosh: operation = 4
        case .atanh: operation = 5
        }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_hyperbolic(operation, top, bottom, UInt32(precision),
                                               buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public enum TrigonometricFunction {
        case sin
        case cos
        case tan
        case asin
        case acos
        case atan
    }

    public static func trigonometric(_ function: TrigonometricFunction,
                                     numerator: String, denominator: String,
                                     degrees: Bool, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        let operation: Int32
        switch function {
        case .sin: operation = 0
        case .cos: operation = 1
        case .tan: operation = 2
        case .asin: operation = 3
        case .acos: operation = 4
        case .atan: operation = 5
        }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_trigonometric(operation, top, bottom,
                                                   degrees ? 1 : 0, UInt32(precision),
                                                   buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func logarithm(numerator: String, denominator: String,
                                 baseNumerator: String, baseDenominator: String,
                                 precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    baseNumerator.withCString { baseTop in
                        baseDenominator.withCString { baseBottom in
                            papercalc_libbf_logarithm_base(top, bottom, baseTop, baseBottom, UInt32(precision),
                                                           buffer.baseAddress!, buffer.count)
                        }
                    }
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func logarithm(numerator: String, denominator: String,
                                 base10: Bool, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_logarithm(top, bottom, base10 ? 1 : 0, UInt32(precision),
                                              buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func combinatorial(n: Int, r: Int, combination: Bool) throws -> String {
        guard (0...1000).contains(n), (0...n).contains(r) else { throw CalculationError.invalidFactorial }
        var output = [CChar](repeating: 0, count: 8192)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            papercalc_libbf_combinatorial_cancellable(UInt32(n), UInt32(r), combination ? 1 : 0,
                                         buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil)
        }
        if status == -9 { throw CancellationError() }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func approximateProgram(_ program: String, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            program.withCString { input in
                papercalc_libbf_program_cancellable(input, UInt32(precision), buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil)
            }
        }
        if status == -9 { throw CancellationError() }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -2 { throw CalculationError.invalidDecimal }
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            if status == -5 { throw CalculationError.divisionByZero }
            if status == -6 { throw CalculationError.undefined }
            if status == -7 { throw CalculationError.outOfRange }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func integerPower(base: String, exponent: Int) throws -> String {
        guard (0...1000).contains(exponent) else { throw CalculationError.invalidDecimal }
        var output = [CChar](repeating: 0, count: 24000)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            base.withCString { input in
                papercalc_libbf_integer_power_cancellable(input, UInt32(exponent), buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil)
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -9 { throw CancellationError() }
            if status == -2 { throw CalculationError.invalidDecimal }
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func rationalPower(baseNumerator: String, baseDenominator: String,
                                     exponentNumerator: String, exponentDenominator: String,
                                     precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            baseNumerator.withCString { bn in baseDenominator.withCString { bd in
                exponentNumerator.withCString { en in exponentDenominator.withCString { ed in
                    papercalc_libbf_rational_power(bn, bd, en, ed, UInt32(precision), buffer.baseAddress!, buffer.count)
                }}
            }}
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -2 { throw CalculationError.invalidDecimal }
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func nthRoot(numerator: String, denominator: String, index: Int64,
                               precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        guard index > 0 else { throw CalculationError.invalidDecimal }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in denominator.withCString { bottom in
                papercalc_libbf_nth_root(top, bottom, UInt64(index), UInt32(precision), buffer.baseAddress!, buffer.count)
            }}
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -2 { throw CalculationError.invalidDecimal }
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func factorial(_ value: Int) throws -> String {
        guard (0...1000).contains(value) else { throw CalculationError.invalidFactorial }
        var output = [CChar](repeating: 0, count: 8192)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            papercalc_libbf_factorial_cancellable(UInt32(value), buffer.baseAddress!, buffer.count, nativeCancellationCheck, nil)
        }
        if status == -9 { throw CancellationError() }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            if status == -4 { throw CalculationError.outputBufferTooSmall }
            throw CalculationError.arithmeticFailure(status)
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func squareRoot(numerator: String, denominator: String, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }
        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            numerator.withCString { top in
                denominator.withCString { bottom in
                    papercalc_libbf_sqrt_fraction(top, bottom, UInt32(precision), buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func squareRoot(_ value: String, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else { throw CalculationError.invalidPrecision }

        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            value.withCString { pointer in
                papercalc_libbf_sqrt(pointer, UInt32(precision), buffer.baseAddress!, buffer.count)
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2: throw CalculationError.invalidDecimal
            case -4: throw CalculationError.outputBufferTooSmall
            default: throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }

    public static func power(base: String, exponent: String, precision: Int = 40) throws -> String {
        guard (1...1000).contains(precision) else {
            throw CalculationError.invalidPrecision
        }

        var output = [CChar](repeating: 0, count: 8192)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            base.withCString { basePointer in
                exponent.withCString { exponentPointer in
                    papercalc_libbf_power(basePointer, exponentPointer,
                                          UInt32(precision), buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        guard status == 0 else {
            switch status {
            case -2:
                throw CalculationError.invalidDecimal
            case -4:
                throw CalculationError.outputBufferTooSmall
            default:
                throw CalculationError.arithmeticFailure(status)
            }
        }
        return output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }
}
