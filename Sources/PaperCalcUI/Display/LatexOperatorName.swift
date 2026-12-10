enum LatexOperatorName {
    private static let spelledOut = [
        "asin": "arcsin", "acos": "arccos", "atan": "arctan",
        "asinh": "arcsinh", "acosh": "arccosh", "atanh": "arctanh"
    ]

    static func forFunction(_ name: String) -> String {
        spelledOut[name] ?? name
    }
}
