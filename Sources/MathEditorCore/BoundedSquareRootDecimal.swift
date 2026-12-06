/// Decimal digits of sqrt(p/q), calculated by long division and digit-by-digit extraction.
/// Inputs match the bounded rational radicands supported by quadratic equations.
public enum BoundedSquareRootDecimal {
    public static func digits(numerator p: Int, denominator q: Int) -> String? {
        guard p > 0, q > 0, p <= 1000, q <= 1000, p * q <= 1000 else { return nil }
        // Little-endian decimal digits; each digit is always in 0...9.
        func normalized(_ value: [Int]) -> [Int] {
            var result = value
            while result.count > 1 && result.last == 0 { result.removeLast() }
            return result
        }
        func multiply(_ value: [Int], by factor: Int, adding addend: Int = 0) -> [Int] {
            var carry = addend, result: [Int] = []
            for digit in value {
                let next = digit * factor + carry
                result.append(next % 10)
                carry = next / 10
            }
            while carry > 0 { result.append(carry % 10); carry /= 10 }
            return normalized(result)
        }
        func lessOrEqual(_ a: [Int], _ b: [Int]) -> Bool {
            if a.count != b.count { return a.count < b.count }
            for i in a.indices.reversed() where a[i] != b[i] { return a[i] < b[i] }
            return true
        }
        func subtract(_ a: [Int], _ b: [Int]) -> [Int] {
            var result = a, borrow = 0
            for i in result.indices {
                var digit = result[i] - (i < b.count ? b[i] : 0) - borrow
                borrow = digit < 0 ? 1 : 0
                if borrow != 0 { digit += 10 }
                result[i] = digit
            }
            return normalized(result)
        }
        let integer = p / q
        let integerGroups = integer >= 100 ? [integer / 100, integer % 100] : [integer]
        var fractionRemainder = p % q
        var remainder = [0], root = [0], output = ""
        for index in 0..<(integerGroups.count + 40) {
            let group: Int
            if index < integerGroups.count {
                group = integerGroups[index]
            } else {
                fractionRemainder *= 100
                group = fractionRemainder / q
                fractionRemainder %= q
            }
            remainder = multiply(remainder, by: 100, adding: group)
            var digit = 9
            while digit > 0 && !lessOrEqual(multiply(multiply(root, by: 20, adding: digit), by: digit), remainder) { digit -= 1 }
            remainder = subtract(remainder, multiply(multiply(root, by: 20, adding: digit), by: digit))
            root = multiply(root, by: 10, adding: digit)
            if index == integerGroups.count { output += "." }
            output += String(digit)
        }
        return output
    }
}
