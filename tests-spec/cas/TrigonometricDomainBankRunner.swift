import Foundation

private struct Request: Decodable { let id: String }
private struct Response: Encodable { let id: String; let result: String?; let error: String? }

@main
private enum TrigonometricDomainBankRunner {
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            let x: [FormulaNode] = [.variable("x")]
            let sine = FormulaNode.function("sin", x, close: .real)
            let cosine = FormulaNode.function("cos", x, close: .real)
            let nodes: [FormulaNode]
            switch request.id {
            case "CAS-SIM-048":
                nodes = [.function("tan", x, close: .real), .operatorSymbol("*"), cosine]
            case "CAS-SIM-049":
                let double = FormulaNode.function("sin", [.number("2"), .variable("x")], close: .real)
                nodes = [.fraction([double], [.number("2"), .operatorSymbol("*"), sine])]
            case "CAS-SIM-052":
                let tangent = FormulaNode.function("tan", x, close: .real)
                nodes = [.number("1"), .operatorSymbol("+"), .power([tangent], [.number("2")])]
            case "CAS-SIM-053":
                nodes = [.power([sine], [.number("4")]), .operatorSymbol("-"), .power([cosine], [.number("4")])]
            default:
                return Response(id: request.id, result: nil, error: "unsupported case")
            }
            do {
                let result = try TrigonometricIdentitySimplifier.simplify(EditorSnapshot(expression: nodes, cursor: Cursor()))
                return Response(id: request.id, result: result, error: nil)
            } catch { return Response(id: request.id, result: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
