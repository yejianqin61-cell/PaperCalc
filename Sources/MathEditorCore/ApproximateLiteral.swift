/// A bounded finite decimal in ordinary or scientific notation.
public struct ApproximateLiteral: Equatable, Sendable {
    public let negative: Bool
    public let mantissa: String
    public let exponent: Int

    public init?(_ text: String) {
        let negative = text.hasPrefix("-")
        let unsigned = negative ? String(text.dropFirst()) : text
        let parts = unsigned.lowercased().split(separator: "e", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), !parts[0].isEmpty, parts[0].utf8.count <= 128,
              parts[0].utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
              parts[0].utf8.contains(where: { (48...57).contains($0) }),
              parts[0].filter({ $0 == "." }).count <= 1 else { return nil }
        let exponent: Int
        if parts.count == 2 {
            guard let value = Int(parts[1]), (-1000...1000).contains(value) else { return nil }
            exponent = value
        } else { exponent = 0 }
        self.negative = negative
        self.mantissa = String(parts[0])
        self.exponent = exponent
    }
}
