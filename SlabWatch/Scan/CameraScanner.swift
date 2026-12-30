import SwiftUI
import Vision
import VisionKit

// The live camera on a real iPhone. A barcode is used at once. A cert printed on the label must be the same in
// three looks in a row (CertSteadiness) before it counts. Each read also takes a still, so the label can be read.
struct CameraScanner: UIViewControllerRepresentable {
    let isRunning: Bool
    let onCert: (String, UIImage?) -> Void
    let onStatus: (String) -> Void

    static var isUsable: Bool {
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let barcodes = DataScannerViewController.RecognizedDataType.barcode(
            symbologies: [.qr, .code128, .i2of5, .itf14, .code39, .code93])
        let scanner = DataScannerViewController(recognizedDataTypes: [barcodes, .text()], qualityLevel: .accurate,
                                                recognizesMultipleItems: true, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if isRunning && !scanner.isScanning {
            do {
                try scanner.startScanning()
            } catch {
                onStatus("The camera could not start: \(error.localizedDescription)")
            }
        } else if !isRunning && scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        return Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: CameraScanner
        private var steadiness = CertSteadiness()
        private var repeats = RepeatGuard()

        init(parent: CameraScanner) {
            self.parent = parent
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            look(at: allItems, scanner: scanner)
        }

        func dataScanner(_ scanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            look(at: allItems, scanner: scanner)
        }

        private func look(at items: [RecognizedItem], scanner: DataScannerViewController) {
            if !parent.isRunning {
                return
            }
            var texts: [String] = []
            for item in items {
                switch item {
                case .barcode(let code):
                    if case .cert(let cert) = CertCleaner.clean(code.payloadStringValue ?? "") {
                        hand(cert, scanner: scanner)
                        return
                    }
                case .text(let text):
                    texts.append(text.transcript)
                @unknown default:
                    break
                }
            }
            let status = steadiness.add(LabelCertPicker.look(texts), at: Date())
            parent.onStatus(LabelCertPicker.words(status, hint: ScanScreen.hint))
            if case .read(let cert) = status {
                hand(cert, scanner: scanner)
            }
        }

        private func hand(_ cert: String, scanner: DataScannerViewController) {
            if !repeats.accept(cert, at: Date()) {
                return
            }
            Task {
                let still = try? await scanner.capturePhoto()
                parent.onCert(cert, still)
            }
        }
    }
}
