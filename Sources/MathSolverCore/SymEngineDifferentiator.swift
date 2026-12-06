import Foundation
import SymEngineBridge

/// Bounded symbolic differentiation through the bundled SymEngine library.
public enum SymEngineDifferentiator {
    public enum DifferentiationError: Error, Equatable {
        case invalidInput
        case outputBufferTooSmall
        case symEngine(Int32)
    }

    public static func differentiate(_ expression: String, variable: String = "x", order: Int = 1) throws -> String {
        guard (1...16).contains(order), !expression.isEmpty, expression.utf8.count <= 8192,
              !expression.utf8.contains(0), !variable.utf8.contains(0) else { throw DifferentiationError.invalidInput }
        var output = [CChar](repeating: 0, count: 65536)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            expression.withCString { expressionPointer in
                variable.withCString { variablePointer in
                    papercalc_differentiate(expressionPointer, variablePointer, UInt32(order), buffer.baseAddress!, buffer.count)
                }
            }
        }
        try Task<Never, Never>.checkCancellation()
        switch status {
        case 0: return String(cString: output)
        case -1: throw DifferentiationError.outputBufferTooSmall
        case -2: throw DifferentiationError.invalidInput
        default: throw DifferentiationError.symEngine(status)
        }
    }
}
