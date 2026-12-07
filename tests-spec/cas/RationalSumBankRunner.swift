import Foundation

private struct Request: Decodable { let id: String; let a: [String]; let b: [String]; let operation: String; let c: [String]; let d: [String] }
private struct Response: Encodable { let id: String; let display: String?; let error: String? }

@main
private enum RationalSumBankRunner {
    static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }
    static func polynomial(_ coefficients: [String]) -> [FormulaNode] {
        var result: [FormulaNode] = []
        for (degree, value) in coefficients.enumerated() {
            if !result.isEmpty { result.append(.operatorSymbol("+")) }
            result.append(operand(value))
            if degree > 0 {
                result.append(.operatorSymbol("*"))
                result.append(degree == 1 ? .variable("x") : .power([.variable("x")], [.number(String(degree))]))
            }
        }
        return result
    }
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            do {
                let snapshot = EditorSnapshot(expression: [.fraction(polynomial(request.a), polynomial(request.b)), .operatorSymbol(request.operation), .fraction(polynomial(request.c), polynomial(request.d))], cursor: Cursor())
                let result = try RationalPolynomialSum.combine(snapshot)
                return Response(id: request.id, display: result, error: nil)
            } catch { return Response(id: request.id, display: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
