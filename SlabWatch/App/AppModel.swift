import Foundation
import Observation

// What the screens show. Every edit goes through the store (saved on the phone first), then a sync is tried.
@MainActor
@Observable
final class AppModel {
    enum Tab: Hashable {
        case scan
        case slabs
        case sync
    }

    enum SyncState: Equatable {
        case upToDate(Date)
        case working
        case waiting        // the server did not answer: the edits stay on the phone
    }

    var tab: Tab = .scan
    var hasProblem = false
    private(set) var problem = ""
    private(set) var slabs: [Slab] = []
    private(set) var waitingCount = 0
    private(set) var syncState: SyncState = .waiting

    private let store: SlabStore
    private let server: DemoServer

    init(store: SlabStore, server: DemoServer) {
        self.store = store
        self.server = server
        refresh()
    }

    // The demo starts fresh at each launch, so the made-up server and the phone always begin with the same list.
    static func start() -> AppModel {
        let file = URL.documentsDirectory.appending(path: "slabs.json")
        try? FileManager.default.removeItem(at: file)
        let server = DemoServer(slabs: DemoData.slabs())
        do {
            let store = try SlabStore(file: file, server: server)
            let model = AppModel(store: store, server: server)
            Task { await model.sync() }
            return model
        } catch {
            fatalError("The slab file could not be opened: \(error)")
        }
    }

    var inHand: [Slab] {
        return slabs.filter { !$0.isSold }
    }

    var sold: [Slab] {
        return slabs.filter { $0.isSold }
    }

    var serverIsReachable: Bool {
        get {
            access(keyPath: \.serverIsReachable)
            return server.isReachable
        }
        set {
            withMutation(keyPath: \.serverIsReachable) {
                server.isReachable = newValue
            }
            Task { await sync() }
        }
    }

    func slab(cert: String) -> Slab? {
        return slabs.first(where: { $0.cert == cert })
    }

    func slab(id: String) -> Slab? {
        return slabs.first(where: { $0.id == id })
    }

    func make(_ edit: Change.Edit) {
        do {
            try store.make(edit)
        } catch {
            problem = "The change could not be saved: \(error.localizedDescription)"
            hasProblem = true
            return
        }
        refresh()
        Task { await sync() }
    }

    func sync() async {
        syncState = .working
        do {
            try await store.sync()
            syncState = store.waitingCount == 0 ? .upToDate(Date()) : .waiting
        } catch {
            syncState = .waiting
        }
        refresh()
    }

    private func refresh() {
        slabs = store.slabs
        waitingCount = store.waitingCount
    }
}
