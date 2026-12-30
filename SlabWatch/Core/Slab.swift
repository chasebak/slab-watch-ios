import Foundation

public enum SaleChannel: String, Codable, CaseIterable, Equatable {
    case cash
    case online

    public var words: String {
        switch self {
        case .cash: return "Cash"
        case .online: return "Online"
        }
    }
}

public struct Sale: Codable, Equatable {
    public var priceCents: Int
    public var channel: SaleChannel
    public var day: String      // "2026-12-30"

    public init(priceCents: Int, channel: SaleChannel, day: String) {
        self.priceCents = priceCents
        self.channel = channel
        self.day = day
    }
}

// One graded card.
public struct Slab: Codable, Equatable, Identifiable {
    public var id: String
    public var cert: String
    public var grader: String
    public var cardName: String
    public var cardNo: String
    public var grade: String
    public var paidCents: Int
    public var marketCents: Int?
    public var dayIn: String
    public var sale: Sale?

    public init(id: String = UUID().uuidString, cert: String, grader: String, cardName: String, cardNo: String,
                grade: String, paidCents: Int, marketCents: Int?, dayIn: String, sale: Sale? = nil) {
        self.id = id
        self.cert = cert
        self.grader = grader
        self.cardName = cardName
        self.cardNo = cardNo
        self.grade = grade
        self.paidCents = paidCents
        self.marketCents = marketCents
        self.dayIn = dayIn
        self.sale = sale
    }

    public var isSold: Bool {
        return sale != nil
    }

    // profit in hand; nil while the slab is not sold
    public var profitCents: Int? {
        guard let sale = sale else {
            return nil
        }
        let inHand = Pricing.moneyInHand(priceCents: sale.priceCents, channel: sale.channel)
        return inHand - paidCents
    }
}

public struct SlabTotals: Equatable {
    public var count = 0
    public var paidCents = 0
    public var marketCents = 0
    public var profitCents = 0

    public static func of(_ slabs: [Slab]) -> SlabTotals {
        var totals = SlabTotals()
        for slab in slabs {
            totals.count += 1
            totals.paidCents += slab.paidCents
            totals.marketCents += slab.marketCents ?? 0
            totals.profitCents += slab.profitCents ?? 0
        }
        return totals
    }
}
