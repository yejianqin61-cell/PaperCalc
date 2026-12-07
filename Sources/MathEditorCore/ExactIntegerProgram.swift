/// Compiles bounded integer and finite-decimal expressions to exact postfix operations.
public enum ExactIntegerProgram {
    public static func compile(_ snapshot: EditorSnapshot) throws -> String {
        let program = try ApproximateProgram.compile(snapshot, integerCombinatorics: true)
        var result: [String] = []
        for token in program.split(separator: ",") {
            if token.first == "#" {
                let text = token.dropFirst()
                let parts = text.split(separator: ".", omittingEmptySubsequences: false)
                guard parts.count <= 2, !text.isEmpty,
                      text.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
                      text.utf8.contains(where: { (48...57).contains($0) }) else {
                    throw ExactCalculation.Failure.unsupported
                }
                var fraction = parts.count == 2 ? String(parts[1]) : ""
                while fraction.last == "0" { fraction.removeLast() }
                let integer = String(parts[0])
                let numerator = integer + fraction
                result.append("#" + (numerator.isEmpty ? "0" : numerator))
                if !fraction.isEmpty {
                    result += ["#1" + String(repeating: "0", count: fraction.count), "/"]
                }
            } else if ["+", "-", "*", "/", "N", "P", "F", "K", "Q", "M", "A"].contains(String(token)) {
                result.append(String(token))
            } else {
                throw ExactCalculation.Failure.unsupported
            }
        }
        let compiled = result.joined(separator: ",")
        guard result.count <= 512, compiled.utf8.count <= 8192 else {
            throw ExactCalculation.Failure.outOfRange
        }
        return compiled
    }
}
