import Foundation

// Splits one total paid for a lot over its slabs in proportion to their market values, in cents.
// Each share is rounded half up; the cents left over by rounding go to
// the slab with the biggest comp (the first one when several tie), so the parts add up to the total exactly.
public enum LotSplit {
    public struct Item: Equatable {
        public let key: String
        public let compCents: Int

        public init(key: String, compCents: Int) {
            self.key = key
            self.compCents = compCents
        }
    }

    public struct Share: Equatable {
        public let key: String
        public let paidCents: Int
        public let how: String
    }

    public enum Problem: Error, Equatable {
        case nothingToShare(leftCents: Int)     // no slab to share over, but money is left
        case alreadyReached(Int, Int)           // known + named reach (amount) of (total)
        case compNotPositive(String)            // that slab's comp is zero or less
    }

    // A lot with slabs already on the list. Those slabs keep their saved paid price; the rest of the
    // total (total - their paid prices) is split over the new slabs by comp. A slab on the list with no paid price
    // (nil or 0) takes nothing off the total.
    public static func splitKeepingPaid(totalCents: Int, onListPaidCents: [Int?], byComp: [Item]) throws -> [Share] {
        var known: [Int] = []
        for paid in onListPaidCents {
            guard let amount = paid, amount > 0 else {
                continue
            }
            known.append(amount)
        }
        return try split(totalCents: totalCents, knownCents: known, byComp: byComp)
    }

    // known = paid prices already set (kept as is); fixed = amounts named for a slab; byComp = the rest
    public static func split(totalCents: Int, knownCents: [Int] = [], fixed: [(key: String, paidCents: Int)] = [],
                             byComp: [Item]) throws -> [Share] {
        var knownSum = 0
        for amount in knownCents {
            knownSum += amount
        }
        var fixedSum = 0
        var result: [Share] = []
        for item in fixed {
            fixedSum += item.paidCents
            result.append(Share(key: item.key, paidCents: item.paidCents, how: "named"))
        }
        let left = totalCents - knownSum - fixedSum
        if byComp.isEmpty {
            if left != 0 {
                throw Problem.nothingToShare(leftCents: left)
            }
            return result
        }
        if left <= 0 {
            throw Problem.alreadyReached(knownSum + fixedSum, totalCents)
        }
        var compSum = 0
        for item in byComp {
            if item.compCents <= 0 {
                throw Problem.compNotPositive(item.key)
            }
            compSum += item.compCents
        }
        var shares: [Share] = []
        var given = 0
        var biggestIndex = 0
        var biggestComp = -1
        var index = 0
        for item in byComp {
            let amount = Pricing.roundDiv(left * item.compCents, compSum)
            let how = "\(Money.text(item.compCents)) comp share"
            shares.append(Share(key: item.key, paidCents: amount, how: how))
            given += amount
            if item.compCents > biggestComp {
                biggestComp = item.compCents
                biggestIndex = index
            }
            index += 1
        }
        let leftOver = left - given
        let biggest = shares[biggestIndex]
        shares[biggestIndex] = Share(key: biggest.key, paidCents: biggest.paidCents + leftOver, how: biggest.how)
        result.append(contentsOf: shares)
        return result
    }
}
