import Foundation

private struct Request: Decodable {
    let id: String
    let kind: String
    let value: Int
    let degrees: Bool?
}

private struct Response: Encodable {
    let id: String
    let result: String?
    let error: String?
    let elapsedMilliseconds: Double
}

@main
private enum PolynomialAntiderivativeBankRunner {
    static func main() throws {
        let requests = try JSONDecoder().decode([Request].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let responses = requests.map { request -> Response in
            let expression: [FormulaNode]
            if request.kind == "monomial" {
                expression = [.power([.variable("x")], [.number(String(request.value))])]
            } else if request.kind == "reciprocal" {
                expression = [.fraction([.number("1")], [.variable("x")])]
            } else if request.kind == "reciprocalPower" {
                let denominator = FormulaNode.power([.variable("x")], [.number(String(request.value))])
                expression = [.fraction([.number("1")], [denominator])]
            } else if request.kind == "positiveQuadraticRoot" || request.kind == "circularQuadraticRoot" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let sign = request.kind == "positiveQuadraticRoot" ? "+" : "-"
                expression = [.radical(index: nil, radicand: [.number(String(request.value * request.value)), .operatorSymbol(sign), square])]
            } else if request.kind == "factorableLogDerivative" {
                let a = request.value / 10, b = request.value % 10
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                let top: [FormulaNode] = [.number("2"), .operatorSymbol("*"), x, .operatorSymbol("+"), .number(String(a + b))]
                let bottom: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(a + b)), .operatorSymbol("*"), x, .operatorSymbol("+"), .number(String(a * b))]
                expression = [.fraction(top, bottom)]
            } else if request.kind == "xShiftReciprocal" {
                let x = FormulaNode.variable("x")
                let shifted = FormulaNode.paren([x, .operatorSymbol("+"), .number(String(request.value))], close: .real)
                expression = [.fraction([.number("1")], [x, .operatorSymbol("*"), shifted])]
            } else if request.kind == "shiftedPositiveQuadratic" {
                let a = request.value / 10, b = request.value % 10
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                expression = [.fraction([.number("1")], [square, .operatorSymbol("+"), .number(String(2 * a)), .operatorSymbol("*"), x, .operatorSymbol("+"), .number(String(a * a + b * b))])]
            } else if request.kind == "perfectSquareReciprocal" {
                let a = request.value
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                expression = [.fraction([.number("1")], [square, .operatorSymbol("+"), .number(String(2 * a)), .operatorSymbol("*"), x, .operatorSymbol("+"), .number(String(a * a))])]
            } else if request.kind == "linearOffsetQuadratic" {
                let a = request.value / 10, c = request.value % 10
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                expression = [.fraction([x, .operatorSymbol("+"), .number(String(c))], [square, .operatorSymbol("+"), .number(String(a * a))])]
            } else if request.kind == "reciprocalXLog" {
                let x = FormulaNode.variable("x")
                expression = [.fraction([.number("1")], [x, .operatorSymbol("*"), .log(base: nil, argument: [x])])]
            } else if request.kind == "sinCubed" || request.kind == "cosCubed" {
                let name = request.kind == "sinCubed" ? "sin" : "cos"
                let argument: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("*"), .variable("x")]
                expression = [.power([.function(name, argument, close: .real)], [.number("3")])]
            } else if request.kind == "expSinProduct" || request.kind == "expCosProduct" {
                let a = request.value / 10, b = request.value % 10
                let name = request.kind == "expSinProduct" ? "sin" : "cos"
                let x = FormulaNode.variable("x")
                let exponential = FormulaNode.power([.variable("e")], [.number(String(a)), .operatorSymbol("*"), x])
                expression = [exponential, .operatorSymbol("*"), .function(name, [.number(String(b)), .operatorSymbol("*"), x], close: .real)]
            } else if request.kind == "sinSinProduct" || request.kind == "cosCosProduct" {
                let a = request.value / 10, b = request.value % 10
                let name = request.kind == "sinSinProduct" ? "sin" : "cos"
                let x = FormulaNode.variable("x")
                expression = [.function(name, [.number(String(a)), .operatorSymbol("*"), x], close: .real), .operatorSymbol("*"), .function(name, [.number(String(b)), .operatorSymbol("*"), x], close: .real)]
            } else if request.kind == "sinCosProduct" || request.kind == "cosSinProduct" {
                let a = request.value / 10, b = request.value % 10
                let x = FormulaNode.variable("x")
                let sine = FormulaNode.function("sin", [.number(String(a)), .operatorSymbol("*"), x], close: .real)
                let cosine = FormulaNode.function("cos", [.number(String(b)), .operatorSymbol("*"), x], close: .real)
                expression = request.kind == "sinCosProduct" ? [sine, .operatorSymbol("*"), cosine] : [cosine, .operatorSymbol("*"), sine]
            } else if request.kind == "differenceSquaresReciprocal" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                expression = [.fraction([.number("1")], [square, .operatorSymbol("-"), .number(String(request.value * request.value))])]
            } else if request.kind == "squaredQuadraticReciprocal" {
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                let base: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(request.value * request.value))]
                expression = [.fraction([.number("1")], [.power(base, [.number("2")])])]
            } else if request.kind == "powerSin" || request.kind == "powerCos" {
                let name = request.kind == "powerSin" ? "sin" : "cos"
                let degree = request.value / 10, coefficient = request.value % 10
                let x = FormulaNode.variable("x")
                expression = [.power([x], [.number(String(degree))]), .operatorSymbol("*"), .function(name, [.number(String(coefficient)), .operatorSymbol("*"), x], close: .real)]
            } else if request.kind == "xSin" || request.kind == "xCos" {
                let name = request.kind == "xSin" ? "sin" : "cos"
                let x = FormulaNode.variable("x")
                expression = [x, .operatorSymbol("*"), .function(name, [.number(String(request.value)), .operatorSymbol("*"), x], close: .real)]
            } else if request.kind == "tanSquared" || request.kind == "secSquared" {
                let name = request.kind == "tanSquared" ? "tan" : "cos"
                let argument: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("*"), .variable("x")]
                let square = FormulaNode.power([.function(name, argument, close: .real)], [.number("2")])
                expression = request.kind == "tanSquared" ? [square] : [.fraction([.number("1")], [square])]
            } else if request.kind == "inverseCircularRadical" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let root = FormulaNode.radical(index: nil, radicand: [.number(String(request.value * request.value)), .operatorSymbol("-"), square])
                expression = [.fraction([.number("1")], [root])]
            } else if request.kind == "linearRadical" {
                expression = [.radical(index: nil, radicand: [.number(String(request.value)), .operatorSymbol("+"), .variable("x")])]
            } else if request.kind == "squareRoot" {
                expression = [.radical(index: nil, radicand: [.variable("x")])]
            } else if request.kind == "reciprocalSquareRoot" {
                let root = FormulaNode.radical(index: nil, radicand: [.variable("x")])
                expression = [.fraction([.number("1")], [root])]
            } else if request.kind == "halfPower" {
                let exponent = FormulaNode.fraction([.number(String(request.value))], [.number("2")])
                expression = [.power([.variable("x")], [exponent])]
            } else if request.kind == "quadraticReciprocal" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let denominator: [FormulaNode] = [.number(String(request.value * request.value)), .operatorSymbol("+"), square]
                expression = [.fraction([.number("1")], denominator)]
            } else if request.kind == "quadraticLog" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let denominator: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("+"), square]
                expression = [.fraction([.variable("x")], denominator)]
            } else if request.kind == "quadraticRatio" {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let denominator: [FormulaNode] = [.number(String(request.value * request.value)), .operatorSymbol("+"), square]
                expression = [.fraction([square], denominator)]
            } else if request.kind == "quadraticCubic" {
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                let cube = FormulaNode.power([x], [.number("3")])
                let denominator: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("+"), square]
                expression = [.fraction([cube], denominator)]
            } else if request.kind == "naturalLog" {
                let argument: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("*"), .variable("x")]
                expression = [.log(base: nil, argument: argument)]
            } else if request.kind == "powerTimesLog" {
                let degree = request.value / 100
                let coefficient = request.value % 100
                let x = FormulaNode.variable("x")
                let power: FormulaNode = degree == 1 ? x : .power([x], [.number(String(degree))])
                let argument: [FormulaNode] = [.number(String(coefficient)), .operatorSymbol("*"), x]
                expression = [power, .operatorSymbol("*"), .log(base: nil, argument: argument)]
            } else if request.kind == "powerTimesExp" {
                let degree = request.value / 100
                let coefficient = request.value % 100 - 10
                let x = FormulaNode.variable("x")
                let power: FormulaNode = degree == 1 ? x : .power([x], [.number(String(degree))])
                let argument: [FormulaNode] = (coefficient < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(coefficient))), .operatorSymbol("*"), x]
                expression = [power, .operatorSymbol("*"), .power([.variable("e")], argument)]
            } else if request.kind == "quadraticRadicalProduct" || request.kind == "quadraticRadicalQuotient" {
                let x = FormulaNode.variable("x")
                let square = FormulaNode.power([x], [.number("2")])
                let root = FormulaNode.radical(index: nil, radicand: [.number(String(request.value)), .operatorSymbol("+"), square])
                expression = request.kind == "quadraticRadicalProduct" ? [x, .operatorSymbol("*"), root] : [.fraction([x], [root])]
            } else if request.kind == "sinSquared" || request.kind == "cosSquared" {
                let name = request.kind == "sinSquared" ? "sin" : "cos"
                let argument: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("*"), .variable("x")]
                expression = [.power([.function(name, argument, close: .real)], [.number("2")])]
            } else {
                let argument: [FormulaNode] = [.number(String(request.value)), .operatorSymbol("*"), .variable("x")]
                if request.kind == "exp" {
                    expression = [.power([.variable("e")], argument)]
                } else {
                    expression = [.function(request.kind, argument, close: .real)]
                }
            }
            let snapshot = EditorSnapshot(expression: expression, cursor: Cursor())
            let start = DispatchTime.now().uptimeNanoseconds
            do {
                let result = try PolynomialAntiderivative.integrate(snapshot, degrees: request.degrees ?? false)
                let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                return Response(id: request.id, result: result, error: nil, elapsedMilliseconds: elapsed)
            } catch {
                let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                return Response(id: request.id, result: nil, error: String(describing: error), elapsedMilliseconds: elapsed)
            }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(responses))
    }
}
