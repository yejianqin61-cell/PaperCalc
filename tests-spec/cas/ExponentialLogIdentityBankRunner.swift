import Foundation

private struct Request: Decodable { let id, kind: String; let degree: Int }
private struct Response: Encodable { let id: String; let result: String?; let error: String? }

@main
private enum ExponentialLogIdentityBankRunner {
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            let x = FormulaNode.variable("x")
            func exp(_ body: [FormulaNode]) -> FormulaNode { .power([.variable("e")], body) }
            func ln(_ body: [FormulaNode]) -> FormulaNode { .log(base: nil, argument: body) }
            let positive = exp([x]), negative = exp([.operatorSymbol("-"), x])
            let nodes: [FormulaNode]
            switch request.kind {
            case "exp-ln":
                guard (1...16).contains(request.degree) else { return Response(id: request.id, result: nil, error: "invalid degree") }
                let argument = request.degree == 1 ? x : .power([x], [.number(String(request.degree))])
                nodes = [exp([ln([argument])])]
            case "ln-reciprocal": nodes = [ln([x]), .operatorSymbol("+"), ln([.fraction([.number("1")], [x])])]
            case "ln-square-difference": nodes = [ln([.power([x], [.number("2")])]), .operatorSymbol("-"), .number("2"), .operatorSymbol("*"), ln([x])]
            case "exp-double-ln": nodes = [exp([.number("2"), .operatorSymbol("*"), ln([x])])]
            case "ln-duplicate": nodes = [ln([x]), .operatorSymbol("+"), ln([x])]
            case "ln-exp": nodes = [ln([positive])]
            case "exp-product": nodes = [positive, .operatorSymbol("*"), negative]
            case "ln-sum": nodes = [ln([positive]), .operatorSymbol("+"), ln([negative])]
            default: return Response(id: request.id, result: nil, error: "unsupported kind")
            }
            do {
                let result = try ExponentialLogIdentitySimplifier.simplify(EditorSnapshot(expression: nodes, cursor: Cursor()))
                return Response(id: request.id, result: result, error: nil)
            } catch { return Response(id: request.id, result: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
