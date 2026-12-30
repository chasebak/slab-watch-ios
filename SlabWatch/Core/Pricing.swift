import Foundation

// The money math of the app, in whole cents.
//   price for a profit step  = paid x (1 + step), UP to a whole dollar
//   buy check (most to pay)  = market x (1 - fee) / (1 + step), DOWN to the cent
//   online price for a step  = the smallest whole dollar that leaves paid x (1 + step) after the fee
// Rates are basis points (8% = 800, 85% = 8500), so no money ever goes through a Double.
public enum Pricing {
    public static let whole = 10_000
    public static let steps: [Int] = [800, 1_200, 1_600]
    public static let onlineKeepBP = 8_500

    // ceil(a / b) for a >= 0, b > 0
    static func ceilDiv(_ a: Int, _ b: Int) -> Int {
        let quotient = a / b
        if quotient * b == a {
            return quotient
        }
        return quotient + 1
    }

    // a / b with half rounded away from zero; b > 0
    static func roundDiv(_ a: Int, _ b: Int) -> Int {
        let sign = a < 0 ? -1 : 1
        let size = abs(a)
        let quotient = size / b
        let rest = size - quotient * b
        if rest * 2 >= b {
            return sign * (quotient + 1)
        }
        return sign * quotient
    }

    public static func cashPrice(paidCents: Int, stepBP: Int) -> Int? {
        if paidCents <= 0 || stepBP < 0 {
            return nil
        }
        return ceilDiv(paidCents * (whole + stepBP), 100 * whole) * 100
    }

    public static func onlinePrice(paidCents: Int, stepBP: Int, keepBP: Int = onlineKeepBP) -> Int? {
        if paidCents <= 0 || stepBP < 0 || keepBP <= 0 {
            return nil
        }
        return ceilDiv(paidCents * (whole + stepBP), 100 * keepBP) * 100
    }

    public static func buyCheck(marketCents: Int, stepBP: Int, keepBP: Int = onlineKeepBP) -> Int? {
        if marketCents <= 0 || stepBP < 0 || keepBP <= 0 {
            return nil
        }
        return (marketCents * keepBP) / (whole + stepBP)
    }

    // what a sale leaves in hand
    public static func moneyInHand(priceCents: Int, channel: SaleChannel, keepBP: Int = onlineKeepBP) -> Int {
        switch channel {
        case .cash:
            return priceCents
        case .online:
            return roundDiv(priceCents * keepBP, whole)
        }
    }

    // profit % in tenths of a percent (333 = 33.3%); nil when nothing was paid
    public static func profitTenths(profitCents: Int, paidCents: Int) -> Int? {
        if paidCents <= 0 {
            return nil
        }
        return roundDiv(profitCents * 1000, paidCents)
    }

    public static func percentText(tenths: Int) -> String {
        let sign = tenths < 0 ? "-" : ""
        let size = abs(tenths)
        return "\(sign)\(size / 10).\(size % 10)%"
    }

    public static func stepText(_ stepBP: Int) -> String {
        if stepBP % 100 == 0 {
            return "\(stepBP / 100)%"
        }
        return percentText(tenths: stepBP / 10)
    }
}
