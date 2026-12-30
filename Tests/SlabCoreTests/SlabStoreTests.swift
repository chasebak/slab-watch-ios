import XCTest
@testable import SlabCore

@MainActor
final class SlabStoreTests: XCTestCase {
    var file: URL!

    override func setUp() async throws {
        file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: file)
    }

    func newSlab(_ cert: String = "90000131") -> Slab {
        return DemoData.made(cert, "Thunderhorn", "131", "10", paid: 5_000, market: nil, dayIn: "2026-12-30")
    }

    func testAnEditMadeOfflineIsKeptAndSentLater() async throws {
        let server = DemoServer(slabs: DemoData.slabs())
        server.isReachable = false
        let store = try SlabStore(file: file, server: server)
        try store.make(.add(newSlab()))
        do {
            try await store.sync()
            XCTFail("the server is away")
        } catch {
            XCTAssertEqual(error as? ServerProblem, .notReachable)
        }
        XCTAssertEqual(store.waitingCount, 1)

        // the app was closed and opened again
        let reopened = try SlabStore(file: file, server: server)
        XCTAssertEqual(reopened.waitingCount, 1)
        XCTAssertNotNil(reopened.slab(cert: "90000131"))
        server.isReachable = true
        try await reopened.sync()
        XCTAssertEqual(reopened.waitingCount, 0)
        let onServer = try await server.fetchSlabs()
        XCTAssertEqual(onServer, reopened.slabs)
        XCTAssertEqual(onServer.count, DemoData.slabs().count + 1)
    }

    func testAChangeSentTwiceCountsOnce() async throws {
        let server = DemoServer(slabs: DemoData.slabs())
        let sell = Change(edit: .sell(slabID: "demo-90000014", sale: Sale(priceCents: 7_000, channel: .cash, day: "2026-12-30")))
        try await server.send([sell])
        try await server.send([Change(edit: .undoSale(slabID: "demo-90000014"))])
        try await server.send([sell])
        let slabs = try await server.fetchSlabs()
        XCTAssertNil(slabs.first(where: { $0.cert == "90000014" })?.sale)
    }

    func testTheSameCertIsNotAddedTwice() {
        let once = Change(edit: .add(newSlab())).applied(to: [])
        var again = newSlab()
        again.id = "another"
        XCTAssertEqual(Change(edit: .add(again)).applied(to: once), once)
    }

    // the server answers slowly, and an edit is made meanwhile
    final class SlowServer: SlabServer {
        let inner = DemoServer(slabs: DemoData.slabs())
        var duringFetch: (@MainActor () throws -> Void)?

        func send(_ changes: [Change]) async throws {
            try await inner.send(changes)
        }

        func fetchSlabs() async throws -> [Slab] {
            let slabs = try await inner.fetchSlabs()
            try await duringFetch?()
            return slabs
        }
    }

    func testAnEditMadeDuringASyncIsNotLost() async throws {
        let server = SlowServer()
        let store = try SlabStore(file: file, server: server)
        server.duringFetch = { try store.make(.add(self.newSlab())) }
        try await store.sync()
        XCTAssertNotNil(store.slab(cert: "90000131"))
        XCTAssertEqual(store.waitingCount, 1)
        server.duringFetch = nil
        try await store.sync()
        XCTAssertEqual(store.waitingCount, 0)
        XCTAssertNotNil(store.slab(cert: "90000131"))
    }

    func testDemoCertsAreUnique() {
        var certs: Set<String> = []
        for slab in DemoData.slabs() {
            certs.insert(slab.cert)
        }
        XCTAssertEqual(certs.count, DemoData.slabs().count)
    }
}
