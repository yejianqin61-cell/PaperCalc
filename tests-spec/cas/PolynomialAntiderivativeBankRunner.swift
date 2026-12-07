import Foundation

private struct Request: Decodable {
    let id: String
    let power: Int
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
            let snapshot = EditorSnapshot(expression: [.power([.variable("x")], [.number(String(request.power))])], cursor: Cursor())
            let start = DispatchTime.now().uptimeNanoseconds
            do {
                let result = try PolynomialAntiderivative.integrate(snapshot, degrees: false)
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
