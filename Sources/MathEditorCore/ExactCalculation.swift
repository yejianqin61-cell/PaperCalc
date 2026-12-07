/// Evaluates operations with exact results representable as bounded rational numbers.
public enum ExactCalculation {
    public enum Failure: Error, Equatable {
        case incomplete
        case unsupported
        case divisionByZero
        case undefined
        case outOfRange
    }

    public struct Value: Sendable {
        fileprivate let numerator: Int64
        fileprivate let denominator: Int64

        public var exact: String {
            denominator == 1 ? String(numerator) : "\(numerator)/\(denominator)"
        }

        /// True for a reduced rational coefficient equal to an odd multiple of one half.
        public var isOddHalfInteger: Bool { denominator == 2 && !numerator.isMultiple(of: 2) }

        /// Whether this reduced rational has an even denominator.
        public var hasEvenDenominator: Bool { denominator.isMultiple(of: 2) }

        public var piMultipleExact: String {
            if numerator == 0 { return "0" }
            let sign = numerator < 0 ? "-" : ""
            let magnitude = numerator.magnitude == 1 ? "" : String(numerator.magnitude)
            let divisor = denominator == 1 ? "" : "/\(denominator)"
            return sign + magnitude + "π" + divisor
        }

        public static let displayPrecisionRange = 10...30

        public var decimal: String {
            decimal(significantDigits: Self.displayPrecisionRange.lowerBound)
        }

        public func decimal(significantDigits: Int) -> String {
            if numerator == 0 { return "0" }
            let precision = min(max(significantDigits, Self.displayPrecisionRange.lowerBound),
                                Self.displayPrecisionRange.upperBound)
            let divisor = denominator.magnitude
            var remainder = numerator.magnitude % divisor
            var digits = Array(String(numerator.magnitude / divisor).utf8)
            var wholeCount = digits.count
            var significantCount = digits == [48] ? 0 : digits.count

            // Generate one extra digit for rounding. Leading fractional zeros do not count.
            while significantCount <= precision, remainder != 0 {
                let step = divisor.dividingFullWidth(remainder.multipliedFullWidth(by: 10))
                digits.append(48 + UInt8(step.quotient))
                remainder = step.remainder
                if significantCount > 0 || step.quotient != 0 { significantCount += 1 }
            }

            if significantCount > precision {
                let roundingIndex = digits.count - (significantCount - precision)
                let roundUp = digits[roundingIndex] >= 53
                digits.removeSubrange(roundingIndex...)
                if roundUp {
                    var index = digits.endIndex
                    while index > digits.startIndex, digits[index - 1] == 57 {
                        index -= 1
                        digits[index] = 48
                    }
                    if index > digits.startIndex {
                        digits[index - 1] += 1
                    } else {
                        digits.insert(49, at: 0)
                        wholeCount += 1
                    }
                }
            }

            while digits.count < wholeCount { digits.append(48) }
            while digits.count > wholeCount, digits.last == 48 { digits.removeLast() }
            if digits.count > wholeCount { digits.insert(46, at: wholeCount) }
            if numerator < 0 { digits.insert(45, at: 0) }
            return String(decoding: digits, as: UTF8.self)
        }
    }

    public static func evaluate(_ snapshot: EditorSnapshot) throws -> String {
        try value(for: snapshot).exact
    }

    public static func value(for snapshot: EditorSnapshot) throws -> Value {
        let value = try evaluate(.sequence(snapshot.expression.map(\.ir)))
        return Value(numerator: value.numerator, denominator: value.denominator)
    }

    /// Returns a rational coefficient only when the complete formula is provably a multiple of π.
    public static func piMultiple(for snapshot: EditorSnapshot) throws -> Value {
        var parser = PiSequenceParser(nodes: snapshot.expression.map(\.ir))
        let term = try parser.sum()
        guard parser.position == parser.nodes.count, case let .multiple(value) = term else { throw Failure.unsupported }
        return Value(numerator: value.numerator, denominator: value.denominator)
    }

    private enum PiTerm {
        case rational(Rational)
        case multiple(Rational)

        func negated() throws -> PiTerm {
            switch self {
            case let .rational(value): return .rational(try value.negated())
            case let .multiple(value): return .multiple(try value.negated())
            }
        }

        func adding(_ other: PiTerm) throws -> PiTerm {
            switch (self, other) {
            case let (.rational(a), .rational(b)): return .rational(try a.adding(b))
            case let (.multiple(a), .multiple(b)): return .multiple(try a.adding(b))
            case let (.rational(a), .multiple(b)) where a.numerator == 0: return .multiple(b)
            case let (.multiple(a), .rational(b)) where b.numerator == 0: return .multiple(a)
            default: throw Failure.unsupported
            }
        }

        func multiplied(by other: PiTerm) throws -> PiTerm {
            switch (self, other) {
            case let (.rational(a), .rational(b)): return .rational(try a.multiplied(by: b))
            case let (.multiple(a), .rational(b)), let (.rational(a), .multiple(b)):
                return .multiple(try a.multiplied(by: b))
            default: throw Failure.unsupported
            }
        }

        func divided(by other: PiTerm) throws -> PiTerm {
            switch (self, other) {
            case let (.rational(a), .rational(b)): return .rational(try a.divided(by: b))
            case let (.multiple(a), .rational(b)): return .multiple(try a.divided(by: b))
            default: throw Failure.unsupported
            }
        }
    }

    private static func evaluatePi(_ expression: MathIR) throws -> PiTerm {
        switch expression {
        case .symbol("pi"), .symbol("π"): return .multiple(try Rational(1, 1))
        case let .fraction(numerator, denominator):
            return try evaluatePi(numerator).divided(by: evaluatePi(denominator))
        case let .sequence(nodes):
            var parser = PiSequenceParser(nodes: nodes)
            let value = try parser.sum()
            guard parser.position == nodes.count else { throw Failure.unsupported }
            return value
        case .hole: throw Failure.incomplete
        default: return .rational(try evaluate(expression))
        }
    }

    private struct PiSequenceParser {
        let nodes: [MathIR]
        var position = 0
        var next: MathIR? { nodes.indices.contains(position) ? nodes[position] : nil }

        mutating func sum() throws -> PiTerm {
            var result = try product()
            while next == .symbol("+") || next == .symbol("-") {
                let subtract = next == .symbol("-")
                position += 1
                let term = try product()
                result = try result.adding(subtract ? term.negated() : term)
            }
            return result
        }

        mutating func product() throws -> PiTerm {
            var result = try operand()
            while let node = next {
                switch node {
                case .symbol("*"), .symbol("/"):
                    position += 1
                    let factor = try operand()
                    result = try node == .symbol("/") ? result.divided(by: factor) : result.multiplied(by: factor)
                case .literal, .fraction, .sequence, .call, .hole, .symbol("pi"), .symbol("π"):
                    result = try result.multiplied(by: operand())
                default: return result
                }
            }
            return result
        }

        mutating func operand() throws -> PiTerm {
            var negative = false
            while next == .symbol("+") || next == .symbol("-") {
                if next == .symbol("-") { negative.toggle() }
                position += 1
            }
            guard let node = next else { throw Failure.incomplete }
            position += 1
            var value = try ExactCalculation.evaluatePi(node)
            while next == .symbol("%") || next == .symbol("!") {
                if next == .symbol("%") {
                    value = try value.divided(by: .rational(Rational(100, 1)))
                } else {
                    guard case let .rational(number) = value else { throw Failure.unsupported }
                    value = .rational(try number.factorial())
                }
                position += 1
            }
            return try negative ? value.negated() : value
        }
    }

    static func value(forIR expression: MathIR) throws -> Value {
        let value = try evaluate(expression)
        return Value(numerator: value.numerator, denominator: value.denominator)
    }

    private static func evaluate(_ expression: MathIR) throws -> Rational {
        switch expression {
        case let .literal(text):
            return try Rational(decimalLiteral: text)
        case let .call("abs", arguments) where arguments.count == 1:
            let value = try evaluate(arguments[0])
            return try value.numerator < 0 ? value.negated() : value
        case let .call("power", arguments) where arguments.count == 2:
            let base = try evaluate(arguments[0])
            let exponent = try evaluate(arguments[1])
            guard exponent.denominator == 1 else { throw Failure.unsupported }
            return try base.raised(to: exponent.numerator)
        case let .call("radical", arguments) where arguments.count == 2:
            let index = try evaluate(arguments[0])
            guard index.denominator == 1, index.numerator > 0 else { throw Failure.undefined }
            return try evaluate(arguments[1]).root(index: index.numerator)
        case let .fraction(numerator, denominator):
            return try evaluate(numerator).divided(by: evaluate(denominator))
        case let .sequence(nodes):
            var parser = SequenceParser(nodes: nodes)
            let result = try parser.sum()
            guard parser.position == nodes.count else { throw Failure.unsupported }
            return result
        case .hole:
            throw Failure.incomplete
        case .call, .symbol:
            throw Failure.unsupported
        }
    }

    private struct SequenceParser {
        let nodes: [MathIR]
        var position = 0

        mutating func sum() throws -> Rational {
            var value = try product()
            while let operation = next, operation == .symbol("+") || operation == .symbol("-") {
                position += 1
                let term = try product()
                value = try value.adding(operation == .symbol("-") ? term.negated() : term)
            }
            return value
        }

        private mutating func product() throws -> Rational {
            var value = try combinatorial()
            while let node = next {
                switch node {
                case .symbol("*"), .symbol("/"), .symbol("mod"):
                    position += 1
                    let factor = try combinatorial()
                    switch node {
                    case .symbol("/"): value = try value.divided(by: factor)
                    case .symbol("mod"): value = try value.modulo(factor)
                    default: value = try value.multiplied(by: factor)
                    }
                case .literal, .fraction, .sequence, .call, .hole:
                    let factor = try combinatorial()
                    value = try value.multiplied(by: factor)
                default:
                    return value
                }
            }
            return value
        }

        private mutating func combinatorial() throws -> Rational {
            var value = try operand()
            while next == .symbol("nPr") || next == .symbol("nCr") {
                let combination = next == .symbol("nCr")
                position += 1
                value = try value.combinatorial(operand(), combination: combination)
            }
            return value
        }

        private mutating func operand() throws -> Rational {
            var negative = false
            while let node = next, node == .symbol("+") || node == .symbol("-") {
                if node == .symbol("-") { negative.toggle() }
                position += 1
            }
            guard let node = next else { throw Failure.incomplete }
            position += 1
            var value = try ExactCalculation.evaluate(node)
            while next == .symbol("%") || next == .symbol("!") {
                let operation = next
                position += 1
                if operation == .symbol("%") {
                    value = try value.divided(by: Rational(100, 1))
                } else {
                    value = try value.factorial()
                }
            }
            return try negative ? value.negated() : value
        }

        private var next: MathIR? {
            nodes.indices.contains(position) ? nodes[position] : nil
        }
    }

    private struct Rational {
        let numerator: Int64
        let denominator: Int64

        init(_ numerator: Int64, _ denominator: Int64) throws {
            guard denominator != 0 else { throw Failure.divisionByZero }
            if numerator == 0 {
                self.numerator = 0
                self.denominator = 1
                return
            }
            let divisor = Self.gcd(numerator.magnitude, denominator.magnitude)
            if divisor > UInt64(Int64.max) {
                // Both operands are Int64.min.
                self.numerator = 1
                self.denominator = 1
                return
            }
            let sign: Int64 = denominator < 0 ? -1 : 1
            self.numerator = try Self.checked((numerator / Int64(divisor)).multipliedReportingOverflow(by: sign))
            self.denominator = try Self.checked((denominator / Int64(divisor)).multipliedReportingOverflow(by: sign))
        }

        init(decimalLiteral text: String) throws {
            guard !text.isEmpty else { throw Failure.incomplete }
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count <= 2,
                  parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } })
            else { throw Failure.unsupported }

            let whole = parts[0]
            let fraction = parts.count == 2 ? parts[1] : ""
            guard !whole.isEmpty || !fraction.isEmpty else { throw Failure.incomplete }
            let significantFraction = fraction.reversed().drop(while: { $0 == "0" }).reversed()
            let digits = (String(whole) + String(significantFraction)).drop(while: { $0 == "0" })
            guard let number = digits.isEmpty ? 0 : Int64(digits) else { throw Failure.outOfRange }
            guard significantFraction.count <= 18 else { throw Failure.outOfRange }
            var scale: Int64 = 1
            for _ in significantFraction { scale *= 10 }
            try self.init(number, scale)
        }

        func raised(to exponent: Int64) throws -> Self {
            var remaining = exponent.magnitude
            if remaining == 0 { return try Self(1, 1) }
            var factor = exponent < 0 ? try Self(denominator, numerator) : self
            var result = try Self(1, 1)
            while remaining > 0 {
                if remaining.isMultiple(of: 2) == false { result = try result.multiplied(by: factor) }
                remaining /= 2
                if remaining > 0 { factor = try factor.multiplied(by: factor) }
            }
            return result
        }

        func root(index: Int64) throws -> Self {
            if index == 1 { return self }
            if numerator < 0, index.isMultiple(of: 2) { throw Failure.undefined }
            guard let numeratorRoot = Self.perfectRoot(numerator.magnitude, index: index),
                  let denominatorRoot = Self.perfectRoot(denominator.magnitude, index: index)
            else { throw Failure.unsupported }
            return try Self(numerator < 0 ? -Int64(numeratorRoot) : Int64(numeratorRoot), Int64(denominatorRoot))
        }

        private static func perfectRoot(_ value: UInt64, index: Int64) -> UInt64? {
            if value < 2 { return value }
            guard index <= 63 else { return nil }
            var low: UInt64 = 2
            var high = value
            while low <= high {
                let candidate = low + (high - low) / 2
                var product: UInt64 = 1
                var exceedsValue = false
                for _ in 0..<index {
                    if product > value / candidate {
                        exceedsValue = true
                        break
                    }
                    product *= candidate
                }
                if !exceedsValue, product == value { return candidate }
                if exceedsValue { high = candidate - 1 }
                else { low = candidate + 1 }
            }
            return nil
        }

        func modulo(_ other: Self) throws -> Self {
            guard denominator == 1, other.denominator == 1 else { throw Failure.undefined }
            guard other.numerator != 0 else { throw Failure.divisionByZero }
            let divisor = other.numerator.magnitude
            let remainder = numerator.magnitude % divisor
            let nonnegative = numerator < 0 && remainder != 0 ? divisor - remainder : remainder
            return try Self(Int64(nonnegative), 1)
        }

        func combinatorial(_ other: Self, combination: Bool) throws -> Self {
            guard denominator == 1, other.denominator == 1, numerator >= 0,
                  other.numerator >= 0, other.numerator <= numerator else { throw Failure.undefined }
            let count = combination ? min(other.numerator, numerator - other.numerator) : other.numerator
            var result: Int64 = 1
            if count > 0 {
                for step in 1...count {
                    var factor = numerator - count + step
                    if combination {
                        var divisor = step
                        let a = Int64(Self.gcd(UInt64(factor), UInt64(divisor)))
                        factor /= a
                        divisor /= a
                        let b = Int64(Self.gcd(UInt64(result), UInt64(divisor)))
                        result /= b
                        divisor /= b
                        guard divisor == 1 else { throw Failure.outOfRange }
                    }
                    result = try Self.checked(result.multipliedReportingOverflow(by: factor))
                }
            }
            return try Self(result, 1)
        }

        func factorial() throws -> Self {
            guard denominator == 1, numerator >= 0 else { throw Failure.undefined }
            guard numerator <= 20 else { throw Failure.outOfRange }
            var result: Int64 = 1
            if numerator >= 2 {
                for factor in 2...numerator {
                    result = try Self.checked(result.multipliedReportingOverflow(by: factor))
                }
            }
            return try Self(result, 1)
        }

        func adding(_ other: Self) throws -> Self {
            // The unreduced sum can exceed Int64 even when its reduced value fits.
            if denominator == other.denominator,
               numerator.addingReportingOverflow(other.numerator).overflow {
                let (magnitude, overflow) = numerator.magnitude.addingReportingOverflow(other.numerator.magnitude)
                guard !overflow else { throw Failure.outOfRange }
                let divisor = Self.gcd(magnitude, denominator.magnitude)
                let reducedMagnitude = magnitude / divisor
                let reducedNumerator: Int64
                if numerator < 0 {
                    if reducedMagnitude == UInt64(Int64.max) + 1 {
                        reducedNumerator = Int64.min
                    } else if let magnitude = Int64(exactly: reducedMagnitude) {
                        reducedNumerator = -magnitude
                    } else { throw Failure.outOfRange }
                } else {
                    guard let magnitude = Int64(exactly: reducedMagnitude) else { throw Failure.outOfRange }
                    reducedNumerator = magnitude
                }
                return try Self(reducedNumerator, denominator / Int64(divisor))
            }
            let divisor = Int64(Self.gcd(denominator.magnitude, other.denominator.magnitude))
            let lhsScale = other.denominator / divisor
            let rhsScale = denominator / divisor
            let lhs = try Self.checked(numerator.multipliedReportingOverflow(by: lhsScale))
            let rhs = try Self.checked(other.numerator.multipliedReportingOverflow(by: rhsScale))
            let sum = try Self.checked(lhs.addingReportingOverflow(rhs))
            // Only the original denominators' common factor can still cancel.
            // Remove it before building the potentially overflowing denominator.
            let cancellation = Int64(Self.gcd(sum.magnitude, UInt64(divisor)))
            let commonDenominator = try Self.checked((denominator / cancellation).multipliedReportingOverflow(by: lhsScale))
            return try Self(sum / cancellation, commonDenominator)
        }

        func multiplied(by other: Self) throws -> Self {
            let left = try Self(numerator, other.denominator)
            let right = try Self(other.numerator, denominator)
            let product = try Self.checked(left.numerator.multipliedReportingOverflow(by: right.numerator))
            let commonDenominator = try Self.checked(left.denominator.multipliedReportingOverflow(by: right.denominator))
            return try Self(product, commonDenominator)
        }

        func divided(by other: Self) throws -> Self {
            try multiplied(by: Self(other.denominator, other.numerator))
        }

        func negated() throws -> Self {
            try Self(Self.checked(Int64.zero.subtractingReportingOverflow(numerator)), denominator)
        }

        private static func checked(_ result: (partialValue: Int64, overflow: Bool)) throws -> Int64 {
            guard !result.overflow else { throw Failure.outOfRange }
            return result.partialValue
        }

        private static func gcd(_ lhs: UInt64, _ rhs: UInt64) -> UInt64 {
            var a = lhs
            var b = rhs
            while b != 0 {
                (a, b) = (b, a % b)
            }
            return a
        }
    }
}
