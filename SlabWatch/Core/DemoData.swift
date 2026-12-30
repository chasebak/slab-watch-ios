import Foundation

// Everything here is made up: the cards, the certs and every amount.
public enum DemoData {
    public struct Label: Identifiable, Equatable {
        public let setLine: String
        public let name: String
        public let variety: String
        public let cardNo: String
        public let gradeWords: String
        public let grade: String
        public let cert: String

        public var id: String { cert }
    }

    // slabs to hold in front of the demo camera: the first is on the list, the others are new
    public static let labels: [Label] = [
        Label(setLine: "2025 MYTHIC EMBER", name: "EMBERFOX", variety: "HOLO", cardNo: "#014",
              gradeWords: "GEM MT", grade: "10", cert: "90000014"),
        Label(setLine: "2026 MYTHIC TIDES JP", name: "TIDEWYRM", variety: "ART RARE", cardNo: "#088",
              gradeWords: "MINT", grade: "9", cert: "90000088"),
        Label(setLine: "2026 MYTHIC STORM", name: "THUNDERHORN", variety: "FULL ART", cardNo: "#131",
              gradeWords: "GEM MT", grade: "10", cert: "90000131"),
    ]

    public static func slabs() -> [Slab] {
        return [
            made("90000014", "Emberfox", "014", "10", paid: 4_400, market: 7_200, dayIn: "2026-12-18"),
            made("90000027", "Mossback Titan", "027", "10", paid: 12_500, market: 16_900, dayIn: "2026-12-15"),
            made("90000033", "Frostmane (JP)", "033", "9", paid: 3_100, market: 4_050, dayIn: "2026-12-12"),
            made("90000046", "Lumen Moth", "046", "10", paid: 6_800, market: 6_100, dayIn: "2026-12-09"),
            made("90000052", "Coral Sentinel", "052", "8", paid: 2_200, market: nil, dayIn: "2026-12-04"),
            made("90000061", "Duskraven", "061", "10", paid: 8_900, market: 13_400, dayIn: "2026-11-22",
                 sale: Sale(priceCents: 12_800, channel: .cash, day: "2026-12-20")),
            made("90000075", "Quartz Golem", "075", "9", paid: 5_200, market: 7_700, dayIn: "2026-11-19",
                 sale: Sale(priceCents: 7_900, channel: .online, day: "2026-12-16")),
        ]
    }

    static func made(_ cert: String, _ name: String, _ cardNo: String, _ grade: String, paid: Int, market: Int?,
                     dayIn: String, sale: Sale? = nil) -> Slab {
        return Slab(id: "demo-\(cert)", cert: cert, grader: "PSA", cardName: name, cardNo: cardNo, grade: grade,
                    paidCents: paid, marketCents: market, dayIn: dayIn, sale: sale)
    }
}

public enum ServerProblem: Error, Equatable {
    case notReachable
}

// Stands in for the server of the private app, inside the phone. `isReachable` plays a lost connection.
public final class DemoServer: SlabServer, @unchecked Sendable {
    private let lock = NSLock()
    private var slabs: [Slab]
    private var seen: Set<String> = []
    private var reachable = true

    public init(slabs: [Slab]) {
        self.slabs = slabs
    }

    public var isReachable: Bool {
        get { lock.withLock { reachable } }
        set { lock.withLock { reachable = newValue } }
    }

    public func send(_ changes: [Change]) async throws {
        try lock.withLock {
            if !reachable {
                throw ServerProblem.notReachable
            }
            for change in changes {
                if seen.contains(change.id) {
                    continue
                }
                seen.insert(change.id)
                slabs = change.applied(to: slabs)
            }
        }
    }

    public func fetchSlabs() async throws -> [Slab] {
        return try lock.withLock {
            if !reachable {
                throw ServerProblem.notReachable
            }
            return slabs
        }
    }
}
