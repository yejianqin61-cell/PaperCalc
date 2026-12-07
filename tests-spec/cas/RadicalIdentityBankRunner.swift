import Foundation

private struct Request: Decodable { let id: String }
private struct Response: Encodable { let id: String; let result: String?; let error: String? }

@main
private enum RadicalIdentityBankRunner {
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            func constantRoot(_ value: String, degree: Int = 2) -> FormulaNode {
                .radical(index: degree == 2 ? nil : [.number(String(degree))], radicand: [.number(value)])
            }
            let constantNodes: [FormulaNode]?
            switch request.id {
            case "CAS-SIM-060": constantNodes = [constantRoot("8")]
            case "CAS-SIM-061": constantNodes = [constantRoot("12"), .operatorSymbol("+"), constantRoot("27")]
            case "CAS-SIM-062": constantNodes = [.fraction([constantRoot("50")], [constantRoot("2")])]
            case "CAS-SIM-065": constantNodes = [constantRoot("54", degree: 3)]
            default: constantNodes = nil
            }
            if let constantNodes {
                do {
                    let result = try ConstantRadicalSimplifier.simplify(EditorSnapshot(expression: constantNodes, cursor: Cursor()))
                    return Response(id: request.id, result: result, error: nil)
                } catch { return Response(id: request.id, result: nil, error: String(describing: error)) }
            }
            let x = FormulaNode.variable("x")
            func power(_ n: String) -> FormulaNode { .power([x], [.number(n)]) }
            func root(_ body: [FormulaNode]) -> FormulaNode { .radical(index: nil, radicand: body) }
            let node: FormulaNode
            switch request.id {
            case "CAS-SIM-063": node = root([power("2")])
            case "CAS-SIM-064": node = .power([root([x])], [.number("2")])
            case "CAS-SIM-066": node = root([.number("16"), power("4")])
            case "CAS-SIM-067": node = .power([.abs([x], close: .real)], [.number("2")])
            case "CAS-SIM-068": node = .abs([.operatorSymbol("-"), x], close: .real)
            case "CAS-SIM-069": node = .abs([power("2")], close: .real)
            case "CAS-SIM-079": node = root([.number("4"), power("2")])
            default: return Response(id: request.id, result: nil, error: "unsupported id")
            }
            do {
                let result = try RadicalIdentitySimplifier.simplify(EditorSnapshot(expression: [node], cursor: Cursor()))
                return Response(id: request.id, result: result, error: nil)
            } catch { return Response(id: request.id, result: nil, error: String(describing: error)) }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
