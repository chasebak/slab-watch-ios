import SwiftUI

struct SyncScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Status", value: statusWords)
                        .accessibilityIdentifier("syncStatus")
                    LabeledContent("Waiting on this phone", value: "\(model.waitingCount)")
                }
                Section {
                    Toggle("Server can be reached", isOn: $model.serverIsReachable)
                        .accessibilityIdentifier("serverSwitch")
                } header: {
                    Text("Demo server")
                } footer: {
                    Text("Turn this off, then sell or add a slab. The change is saved on the phone and waits. "
                        + "Turn it back on and it syncs, once.")
                }
                Section {
                    Text("Every card, cert and price in this app is made up.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Sync")
        }
    }

    private var statusWords: String {
        switch model.syncState {
        case .upToDate(let date):
            return "Up to date · \(date.formatted(date: .omitted, time: .shortened))"
        case .working:
            return "Syncing…"
        case .waiting:
            return "Server away: saved here"
        }
    }
}
