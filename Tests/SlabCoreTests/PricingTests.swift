import XCTest
@testable import SlabCore

final class PricingTests: XCTestCase {
    func testCashPriceGoesUpToAWholeDollar() {
        XCTAssertEqual(Pricing.cashPrice(paidCents: 4_400, stepBP: 800), 4_800)     // 47.52 -> 48
        XCTAssertEqual(Pricing.cashPrice(paidCents: 10_000, stepBP: 1_200), 11_200) // exact stays
        XCTAssertNil(Pricing.cashPrice(paidCents: 0, stepBP: 800))
    }

    func testOnlinePriceIsTheSmallestDollarThatClearsTheStep() throws {
        for paid in [1, 999, 4_400, 12_345, 98_765] {
            for step in Pricing.steps {
                let price = try XCTUnwrap(Pricing.onlinePrice(paidCents: paid, stepBP: step))
                let needed = paid * (Pricing.whole + step)
                XCTAssertGreaterThanOrEqual(price * Pricing.onlineKeepBP, needed)
                XCTAssertLessThan((price - 100) * Pricing.onlineKeepBP, needed)
            }
        }
    }

    func testBuyCheckNeverRoundsUp() {
        XCTAssertEqual(Pricing.buyCheck(marketCents: 7_200, stepBP: 1_200), 5_464)  // 54.642...
    }

    func testProfitOfASale() {
        var slab = DemoData.made("90000001", "Test", "1", "10", paid: 5_000, market: nil, dayIn: "2026-12-01")
        XCTAssertNil(slab.profitCents)
        slab.sale = Sale(priceCents: 8_000, channel: .online, day: "2026-12-02")
        XCTAssertEqual(slab.profitCents, 1_800)
        slab.sale = Sale(priceCents: 4_000, channel: .cash, day: "2026-12-02")
        XCTAssertEqual(slab.profitCents, -1_000)
        XCTAssertEqual(Pricing.percentText(tenths: Pricing.profitTenths(profitCents: -1_000, paidCents: 5_000)!), "-20.0%")
    }

    func testLotSharesAddUpToTheTotal() throws {
        let items = [LotSplit.Item(key: "a", compCents: 3_333), LotSplit.Item(key: "b", compCents: 3_333),
                     LotSplit.Item(key: "c", compCents: 3_334)]
        let shares = try LotSplit.split(totalCents: 10_001, byComp: items)
        var sum = 0
        for share in shares {
            sum += share.paidCents
        }
        XCTAssertEqual(sum, 10_001)
        XCTAssertThrowsError(try LotSplit.split(totalCents: 100, byComp: [LotSplit.Item(key: "a", compCents: 0)]))
    }

    func testMoneyText() {
        XCTAssertEqual(Money.cents(fromText: "$1,234.50"), 123_450)
        XCTAssertNil(Money.cents(fromText: "-5"))
        XCTAssertEqual(Money.text(-310), "-$3.10")
    }
}
