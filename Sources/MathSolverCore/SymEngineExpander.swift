import Foundation
import SymEngineBridge

/// Symbolic expansion through SymEngine. Callers must bound expression complexity.
public enum SymEngineExpander {
    public enum ExpansionError: Error, Equatable {
        case invalidInput
        case outputBufferTooSmall
        case symEngine(Int32)
    }

    public static func expand(_ expression: String) throws -> String {
        guard !expression.isEmpty, expression.utf8.count <= 8192,
              !expression.utf8.contains(0) else { throw ExpansionError.invalidInput }
        var output = [CChar](repeating: 0, count: 65536)
        try Task<Never, Never>.checkCancellation()
        let status = output.withUnsafeMutableBufferPointer { buffer in
            expression.withCString { papercalc_expand($0, buffer.baseAddress!, buffer.count) }
        }
        try Task<Never, Never>.checkCancellation()
        switch status {
        case 0: return String(cString: output)
        case -1: throw ExpansionError.outputBufferTooSmall
        case -2: throw ExpansionError.invalidInput
        default: throw ExpansionError.symEngine(status)
        }
    }
}
