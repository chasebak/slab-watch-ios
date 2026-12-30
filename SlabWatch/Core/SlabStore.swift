import Foundation

// Offline first: every edit is saved on the phone at once and waits in an outbox until the server takes it.
//   1. An edit is applied to the local list and added to the outbox (one file, written atomically).
//   2. sync() sends the outbox in order. Each change has its own id, so a change sent twice counts once.
//   3. The server's list then replaces the local one, and edits still waiting are applied on top again.
// So nothing typed on the phone is lost when the server is away, and nothing is booked twice when a reply is lost.

public struct Change: Codable, Equatable, Identifiable {
    public enum Edit: Codable, Equatable {
        case add(Slab)
        case setMarket(slabID: String, cents: Int?)
        case sell(slabID: String, sale: Sale)
        case undoSale(slabID: String)
    }

    public let id: String
    public let edit: Edit

    public init(id: String = UUID().uuidString, edit: Edit) {
        self.id = id
        self.edit = edit
    }

    // the list with this change made; a slab that is not on the list is left alone
    public func applied(to slabs: [Slab]) -> [Slab] {
        var result = slabs
        switch edit {
        case .add(let slab):
            let isListed = result.contains(where: { $0.id == slab.id || $0.cert == slab.cert })
            if !isListed {
                result.insert(slab, at: 0)
            }
        case .setMarket(let slabID, let cents):
            if let index = result.firstIndex(where: { $0.id == slabID }) {
                result[index].marketCents = cents
            }
        case .sell(let slabID, let sale):
            if let index = result.firstIndex(where: { $0.id == slabID }) {
                result[index].sale = sale
            }
        case .undoSale(let slabID):
            if let index = result.firstIndex(where: { $0.id == slabID }) {
                result[index].sale = nil
            }
        }
        return result
    }
}

public protocol SlabServer: AnyObject {
    // takes the changes in order; a change id seen before is skipped
    func send(_ changes: [Change]) async throws
    func fetchSlabs() async throws -> [Slab]
}

@MainActor
public final class SlabStore {
    struct Saved: Codable, Equatable {
        var slabs: [Slab] = []
        var outbox: [Change] = []
    }

    private var saved: Saved
    private let file: URL
    private let server: SlabServer
    private var isSyncing = false

    public init(file: URL, server: SlabServer) throws {
        self.file = file
        self.server = server
        if FileManager.default.fileExists(atPath: file.path) {
            let data = try Data(contentsOf: file)
            saved = try JSONDecoder().decode(Saved.self, from: data)
        } else {
            saved = Saved()
        }
    }

    public var slabs: [Slab] {
        return saved.slabs
    }

    public var waitingCount: Int {
        return saved.outbox.count
    }

    public func slab(cert: String) -> Slab? {
        return saved.slabs.first(where: { $0.cert == cert })
    }

    public func make(_ edit: Change.Edit) throws {
        let change = Change(edit: edit)
        var next = saved
        next.slabs = change.applied(to: next.slabs)
        next.outbox.append(change)
        try write(next)
    }

    public func sync() async throws {
        if isSyncing {
            return
        }
        isSyncing = true
        defer { isSyncing = false }

        let sending = saved.outbox
        if !sending.isEmpty {
            try await server.send(sending)
            var sentIDs: Set<String> = []
            for change in sending {
                sentIDs.insert(change.id)
            }
            var next = saved
            next.outbox.removeAll(where: { sentIDs.contains($0.id) })
            try write(next)
        }

        let fromServer = try await server.fetchSlabs()
        // an edit made while the server was answering is still in the outbox: keep it on top
        var merged = fromServer
        for change in saved.outbox {
            merged = change.applied(to: merged)
        }
        var next = saved
        next.slabs = merged
        try write(next)
    }

    private func write(_ next: Saved) throws {
        let data = try JSONEncoder().encode(next)
        try data.write(to: file, options: .atomic)
        saved = next
    }
}
