import SwiftUI

struct ScanScreen: View {
    static let hint = "Point the camera at a slab's barcode or front label."

    enum Route: Hashable {
        case slab(id: String)
    }

    // a scanned cert that is not on the list yet, with what its label said
    struct NewScan: Identifiable {
        let cert: String
        let reading: LabelReading
        var id: String { cert }
    }

    @Environment(AppModel.self) private var model
    @State private var path: [Route] = []
    @State private var newScan: NewScan?
    @State private var showLot = false
    @State private var typed = ""
    @State private var status = ScanScreen.hint
    @State private var isReading = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 14) {
                    camera
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("scanStatus")
                    typeBox
                    Button {
                        showLot = true
                    } label: {
                        Label("Split a lot price", systemImage: "square.stack.3d.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("lotButton")
                }
                .padding(.horizontal)
            }
            .navigationTitle("Scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { SyncBadge() }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .slab(let id):
                    SlabCardScreen(slabID: id)
                }
            }
        }
        .sheet(item: $newScan) { scan in
            NewSlabForm(cert: scan.cert, reading: scan.reading) { slab in
                model.make(.add(slab))
                path = [.slab(id: slab.id)]
            }
        }
        .sheet(isPresented: $showLot) {
            LotSplitScreen()
        }
    }

    @ViewBuilder private var camera: some View {
        if CameraScanner.isUsable {
            CameraScanner(isRunning: path.isEmpty && newScan == nil && !showLot && model.tab == .scan,
                          onCert: { cert, still in take(cert: cert, still: still) },
                          onStatus: { status = $0 })
                .frame(height: 430)
                .clipShape(RoundedRectangle(cornerRadius: 18))
        } else {
            DemoCamera(isReading: isReading) { photo in
                take(photo: photo)
            }
        }
    }

    private var typeBox: some View {
        HStack {
            Image(systemName: "keyboard")
                .foregroundStyle(.secondary)
            TextField("Or type a cert", text: $typed)
                .keyboardType(.numbersAndPunctuation)
                .submitLabel(.go)
                .onSubmit(useTyped)
                .accessibilityIdentifier("certBox")
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func useTyped() {
        let raw = typed
        typed = ""
        let result = CertCleaner.clean(raw)
        if case .cert(let cert) = result {
            open(cert, reading: LabelReading())
        } else {
            status = CertCleaner.refusalWords(raw: raw, result: result) ?? ScanScreen.hint
        }
    }

    private func take(cert: String, still: UIImage?) {
        Task {
            var reading = LabelReading()
            if let still = still {
                reading = await LabelReader.read(still)
            }
            // the label of another slab in the picture never fills this one
            if !reading.cert.isEmpty && reading.cert != cert {
                reading = LabelReading()
            }
            open(cert, reading: reading)
        }
    }

    private func take(photo: UIImage) {
        isReading = true
        Task {
            let reading = await LabelReader.read(photo)
            isReading = false
            if case .cert(let cert) = CertCleaner.clean(reading.cert) {
                open(cert, reading: reading)
            } else {
                status = LabelCertPicker.labelNoCertWords
            }
        }
    }

    private func open(_ cert: String, reading: LabelReading) {
        status = ScanScreen.hint
        if let known = model.slab(cert: cert) {
            path = [.slab(id: known.id)]
        } else {
            newScan = NewScan(cert: cert, reading: reading)
        }
    }
}
