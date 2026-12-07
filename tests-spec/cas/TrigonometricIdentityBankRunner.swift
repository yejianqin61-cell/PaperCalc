import Foundation

private struct Request: Decodable { let id, kind, sine, cosine: String }
private struct Response: Encodable { let id: String; let result: String?; let error: String? }

@main
private enum TrigonometricIdentityBankRunner {
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            let sin = FormulaNode.function("sin", [.number(request.sine), .variable("x")], close: .real)
            let cos = FormulaNode.function("cos", [.number(request.cosine), .variable("x")], close: .real)
            let sinSquared = FormulaNode.power([sin], [.number("2")])
            let nodes: [FormulaNode]
            if request.kind == "pythagorean" {
                nodes = [sinSquared, .operatorSymbol("+"), .power([cos], [.number("2")])]
            } else if request.kind == "double-angle" {
                nodes = [cos, .operatorSymbol("+"), .number("2"), sinSquared]
            } else if request.kind == "product" {
                nodes = [sin, .operatorSymbol("*"), cos]
            } else if request.kind == "square-difference" {
                nodes = [.power([cos], [.number("2")]), .operatorSymbol("-"), sinSquared]
            } else { return Response(id: request.id, result: nil, error: "unsupported kind") }
            do {
                let result = try TrigonometricIdentitySimplifier.simplify(EditorSnapshot(expression: nodes, cursor: Cursor()))
                return Response(id: request.id, result: result, error: nil)
            } catch { return Response(id: request.id, result: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
