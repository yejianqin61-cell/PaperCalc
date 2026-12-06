import Foundation
import MathEditorCore

enum NumericSearchPresentation {
    static func endpoint(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(trimmed) {
            if value == 0 {
                let unsignedPlus = trimmed.hasPrefix("+") ? String(trimmed.dropFirst()) : trimmed
                guard let literal = ApproximateLiteral(unsignedPlus),
                      !literal.mantissa.utf8.contains(where: { (49...57).contains($0) }) else { return nil }
            }
            return value
        }
        guard let exact = try? LinearSystemSolver.normalizedCoefficient(trimmed) else { return nil }
        let parts = exact.split(separator: "/")
        guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1,
              denominator != 0 else { return nil }
        let value = numerator / denominator
        return value.isFinite ? value : nil
    }
    static func root(_ value: Double, lower: Double, upper: Double, residual: (Double) -> Double?) -> String? {
        let locale = Locale(identifier: "en_US_POSIX")
        for precision in 12...17 {
            let text = String(format: "%.*g", locale: locale, precision, value == 0 ? 0 : value)
            guard let displayed = Double(text), displayed >= lower, displayed <= upper,
                  abs(displayed - value) <= 1e-10, let error = residual(displayed), error <= 1e-10 else { continue }
            return "x ≈ " + text
        }
        return nil
    }
}
