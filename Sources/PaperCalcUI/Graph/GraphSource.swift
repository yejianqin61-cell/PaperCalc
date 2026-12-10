import MathEditorCore

enum GraphSource: Equatable {
    case empty
    case plottable(polynomial: PolynomialGraph?, trigonometric: TrigonometricGraph?)
    case unsupported

    static let supportedKinds = ["x 的多项式", "sin、cos 套多项式", "tan 套有理常数或一次式"]

    init(snapshot: EditorSnapshot?, degrees: Bool) {
        guard let snapshot, !snapshot.expression.isEmpty else {
            self = .empty
            return
        }
        let polynomial = try? PolynomialGraph(snapshot: snapshot)
        let trigonometric = TrigonometricGraph(snapshot: snapshot, degrees: degrees)
        if polynomial == nil && trigonometric == nil {
            self = .unsupported
        } else {
            self = .plottable(polynomial: polynomial, trigonometric: trigonometric)
        }
    }
}
