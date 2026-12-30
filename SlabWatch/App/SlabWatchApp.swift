import SwiftUI

@main
struct SlabWatchApp: App {
    @State private var model = AppModel.start()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(.lime)
        }
    }
}

extension Color {
    static let lime = Color(red: 0.64, green: 0.90, blue: 0.21)
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            ScanScreen()
                .tabItem { Label("Scan", systemImage: "barcode.viewfinder") }
                .tag(AppModel.Tab.scan)
            SlabListScreen()
                .tabItem { Label("My slabs", systemImage: "square.stack.fill") }
                .tag(AppModel.Tab.slabs)
            SyncScreen()
                .tabItem { Label("Sync", systemImage: "arrow.triangle.2.circlepath") }
                .tag(AppModel.Tab.sync)
        }
        .alert("Something went wrong", isPresented: $model.hasProblem) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.problem)
        }
    }
}
