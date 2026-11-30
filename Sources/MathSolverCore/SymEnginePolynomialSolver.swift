import Foundation
import SymEngineBridge

public enum SymEnginePolynomialSolver {
    public enum SolverError: Error, Equatable {
        case symEngine(Int32)
        case outputBufferTooSmall
    }

    public static func solveRealPolynomial(_ expression: String, variable: String = "x") throws -> [String] {
        let capacity = 4096
        var output = [CChar](repeating: 0, count: capacity)
        let status = output.withUnsafeMutableBufferPointer { outputBuffer in
            expression.withCString { expressionPointer in
                variable.withCString { variablePointer in
                    papercalc_solve_real_polynomial(expressionPointer, variablePointer,
                                                    outputBuffer.baseAddress!, outputBuffer.count)
                }
            }
        }
        guard status == 0 else {
            if status == -1 {
                throw SolverError.outputBufferTooSmall
            }
            throw SolverError.symEngine(status)
        }
        let result = output.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        return result.isEmpty ? [] : result.components(separatedBy: "\n")
    }
}
