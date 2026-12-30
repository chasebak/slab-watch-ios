import UIKit
import Vision

// A still of a slab's front label -> Apple's text recognition on the phone -> LabelParser.
// Nothing is sent anywhere and nothing is looked up.
enum LabelReader {
    static func read(_ photo: UIImage) async -> LabelReading {
        guard let image = photo.cgImage else {
            return LabelReading()
        }
        let orientation = cgOrientation(photo.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let pieces = recognize(image, orientation: orientation)
            return LabelParser.read(pieces)
        }.value
    }

    private static func recognize(_ image: CGImage, orientation: CGImagePropertyOrientation) -> [TextPiece] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        var pieces: [TextPiece] = []
        for observation in request.results ?? [] {
            guard let best = observation.topCandidates(1).first else {
                continue
            }
            let box = observation.boundingBox
            // Vision measures y from the bottom; the parser measures it from the top
            let piece = TextPiece(best.string, x: Double(box.minX), y: Double(1 - box.maxY),
                                  width: Double(box.width), height: Double(box.height))
            pieces.append(piece)
        }
        return pieces
    }

    private static func cgOrientation(_ orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
