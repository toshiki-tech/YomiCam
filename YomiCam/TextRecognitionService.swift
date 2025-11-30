import Foundation
import UIKit
import Vision

struct RecognizedTextResult {
    var lines: [RecognizedTextLine]
    var plainText: String {
        lines
            .map(\.text)
            .joined(separator: "\n")
    }
}

enum TextRecognitionError: Error {
    case noTextFound
}

final class TextRecognitionService {
    func recognizeText(
        in image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        layoutMode: TextLayoutMode
    ) async throws -> RecognizedTextResult {
        switch layoutMode {
        case .auto:
            return try await recognizeAuto(in: image, orientation: orientation)
        case .horizontal:
            return try await recognizeSingle(in: image, orientation: orientation, recognizesVertical: false)
        case .vertical:
            return try await recognizeSingle(in: image, orientation: orientation, recognizesVertical: true)
        }
    }

    private func recognizeAuto(
        in image: CGImage,
        orientation: CGImagePropertyOrientation
    ) async throws -> RecognizedTextResult {
        do {
            let horizontal = try await recognizeSingle(in: image, orientation: orientation, recognizesVertical: false)
            if horizontal.lines.count >= 3 {
                return horizontal
            }
        } catch {
            // Fallback to vertical below
        }
        return try await recognizeSingle(in: image, orientation: orientation, recognizesVertical: true)
    }

    private func recognizeSingle(
        in image: CGImage,
        orientation: CGImagePropertyOrientation,
        recognizesVertical: Bool
    ) async throws -> RecognizedTextResult {
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["ja", "ja-JP", "zh-Hans"]
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if #available(iOS 16.0, *) {
            request.automaticallyDetectsLanguage = true
        }

        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        try handler.perform([request])

        guard let observations = request.results, !observations.isEmpty else {
            throw TextRecognitionError.noTextFound
        }

        let lines: [RecognizedTextLine] = observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            return RecognizedTextLine(text: candidate.string, boundingBox: observation.boundingBox)
        }

        guard !lines.isEmpty else { throw TextRecognitionError.noTextFound }
        return RecognizedTextResult(lines: lines)
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default:
            self = .up
        }
    }
}


