/// Compiles expressions whose intermediate values can remain exact integers.
public enum ExactIntegerProgram {
    public static func compile(_ snapshot: EditorSnapshot) throws -> String {
        let program = try ApproximateProgram.compile(snapshot, integerCombinatorics: true)
        for token in program.split(separator: ",") {
            if token.first == "#" {
                guard token.count > 1, token.dropFirst().utf8.allSatisfy({ (48...57).contains($0) }) else {
                    throw ExactCalculation.Failure.unsupported
                }
            } else if !["+", "-", "*", "/", "N", "P", "F", "K", "Q", "M", "A"].contains(String(token)) {
                throw ExactCalculation.Failure.unsupported
            }
        }
        return program
    }
}
