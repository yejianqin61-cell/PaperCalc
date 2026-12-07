import Foundation

private struct Request: Decodable { let id: String; let numerator: [String]; let denominator: [String] }
private struct Response: Encodable { let id: String; let expression: String?; let originalDenominator: String?; let error: String? }

@main
private enum RationalReductionBankRunner {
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
                let snapshot = EditorSnapshot(expression: [.fraction(polynomial(request.numerator), polynomial(request.denominator))], cursor: Cursor())
                let result = try RationalPolynomialReduction.reduce(snapshot)
                return Response(id: request.id, expression: result.expression, originalDenominator: result.originalDenominator, error: nil)
            } catch { return Response(id: request.id, expression: nil, originalDenominator: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
