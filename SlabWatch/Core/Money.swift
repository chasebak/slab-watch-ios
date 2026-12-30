import Foundation

// Money is kept as whole cents (Int) everywhere. These helpers turn text into cents and cents into text.
public enum Money {
    // $1 billion: anything bigger is a typing slip
    static let maxCents = 100_000_000_000

    // "$1,234.50", "45", " 45.5 " -> 123450, 4500, 4550. nil for "", junk or a negative number.
    // Half a cent or more rounds up (a third decimal is a typing slip, not a price).
    public static func cents(fromText raw: String) -> Int? {
        var cleaned = ""
        for character in raw {
            let isSkipped = character == "$" || character == "," || character == " " || character.isWhitespace
            if !isSkipped {
                cleaned.append(character)
            }
        }
        if cleaned.isEmpty {
            return nil
        }
        let pieces = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        if pieces.count > 2 {
            return nil
        }
        let wholePart = String(pieces[0])
        let fractionPart = pieces.count == 2 ? String(pieces[1]) : ""
        if wholePart.isEmpty && fractionPart.isEmpty {
            return nil
        }
        if !allDigits(wholePart) || !allDigits(fractionPart) {
            return nil
        }
        if wholePart.count > 12 {
            return nil
        }
        let dollars = Int(wholePart) ?? 0
        let paddedFraction = Array(fractionPart + "000")
        let tens = Int(String(paddedFraction[0])) ?? 0
        let ones = Int(String(paddedFraction[1])) ?? 0
        let thousandths = Int(String(paddedFraction[2])) ?? 0
        var total = dollars * 100 + tens * 10 + ones
        if thousandths >= 5 {
            total += 1
        }
        if total > maxCents {
            return nil
        }
        return total
    }

    // a JSON number of dollars (44, 90.48) -> cents, rounded half up
    public static func cents(fromDollars dollars: Double) -> Int? {
        if !dollars.isFinite {
            return nil
        }
        let scaled = (dollars * 100).rounded(.toNearestOrAwayFromZero)
        if abs(scaled) > Double(maxCents) {
            return nil
        }
        return Int(scaled)
    }

    // cents -> a Decimal number of dollars, exact (for sending to the Mac)
    public static func decimalDollars(_ cents: Int) -> Decimal {
        let value = Decimal(cents) / Decimal(100)
        return value
    }

    // 123450 -> "$1,234.50"; -310 -> "-$3.10"
    public static func text(_ cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let size = abs(cents)
        let dollars = size / 100
        let rest = size % 100
        let dollarsText = withCommas(dollars)
        let restText = rest < 10 ? "0\(rest)" : "\(rest)"
        return "\(sign)$\(dollarsText).\(restText)"
    }

    // 123450 -> "1234.50" (for a text box)
    public static func plain(_ cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let size = abs(cents)
        let rest = size % 100
        let restText = rest < 10 ? "0\(rest)" : "\(rest)"
        return "\(sign)\(size / 100).\(restText)"
    }

    // whole dollars with commas: 1234567 -> "1,234,567"
    static func withCommas(_ number: Int) -> String {
        let digits = Array(String(number))
        var out = ""
        var index = 0
        for digit in digits {
            let left = digits.count - index
            if index > 0 && left % 3 == 0 {
                out.append(",")
            }
            out.append(digit)
            index += 1
        }
        return out
    }

    static func allDigits(_ text: String) -> Bool {
        for character in text {
            if !character.isASCII || !character.isNumber {
                return false
            }
        }
        return true
    }
}
