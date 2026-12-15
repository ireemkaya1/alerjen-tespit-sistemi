import Foundation
import ImageIO
import UIKit
import Vision

enum OCRError: Error {
    case invalidImage
}

struct OCR {
    static func recognize(_ image: UIImage, mode: ImageMode) async throws -> String {
        try await recognizeDetailed(image, mode: mode, includeAlternatives: false).text
    }

    static func recognizeDetailed(
        _ image: UIImage, mode: ImageMode, includeAlternatives: Bool = true
    ) async throws -> OCRResult {
        let clock = ContinuousClock()
        let start = clock.now
        let processed = try await ImagePrep.process(image, mode: mode)

        guard let cgImage = processed.cgImage else {
            throw OCRError.invalidImage
        }

        let orientation = processed.imageOrientation.cgOrientation
        let geometry = OCRResult.ImageGeometry(
            pixelWidth: cgImage.width, pixelHeight: cgImage.height, orientationEXIF: orientation.rawValue
        )
        let modeName = mode.rawValue
        let task = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false

            let supported = try request.supportedRecognitionLanguages()
            let preferred = ["tr-TR", "en-US"]
            let languages = preferred.filter(supported.contains)

            if !languages.isEmpty {
                request.recognitionLanguages = languages
            }

#if DEBUG
            print("OCR - Vision request revision: \(request.revision)")
            print("OCR - Supported recognition languages: \(supported)")
            print("OCR - Recognition languages in use: \(request.recognitionLanguages)")
#endif

            let handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: orientation,
                options: [:]
            )

            let visionStart = clock.now
            try handler.perform([request])
            let visionElapsed = visionStart.duration(to: clock.now)
            try Task.checkCancellation()

            let observations = (request.results ?? []).enumerated().map { index, observation in
                let primary = observation.topCandidates(1).first.map {
                    OCRResult.Candidate(text: $0.string, confidence: $0.confidence)
                }
                let alternatives = includeAlternatives && primary != nil
                    ? observation.topCandidates(OCRResult.Observation.alternativeLimit + 1).dropFirst().map {
                        OCRResult.Candidate(text: $0.string, confidence: $0.confidence)
                    }
                    : []
                return OCRResult.Observation(
                    index: index, box: OCRResult.Box(observation.boundingBox),
                    primary: primary, alternatives: alternatives
                )
            }
            try Task.checkCancellation()
            return OCRResult(
                mode: modeName, image: geometry, observations: observations,
                visionDurationSeconds: visionElapsed.secondsValue,
                totalDurationSeconds: start.duration(to: clock.now).secondsValue
            )
        }

        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }
}

private extension Duration {
    nonisolated var secondsValue: Double {
        let parts = components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

private extension UIImage.Orientation {
    var cgOrientation: CGImagePropertyOrientation {
        switch self {
        case .up:
            return .up
        case .upMirrored:
            return .upMirrored
        case .down:
            return .down
        case .downMirrored:
            return .downMirrored
        case .left:
            return .left
        case .leftMirrored:
            return .leftMirrored
        case .right:
            return .right
        case .rightMirrored:
            return .rightMirrored
        @unknown default:
            return .up
        }
    }
}
