import Foundation
import ImageIO

nonisolated struct OCRResult: Codable, Equatable, Sendable {
    struct Candidate: Codable, Equatable, Sendable {
        let text: String
        let confidence: Float
    }

    struct Box: Codable, Equatable, Sendable {
        let x: Double
        let y: Double
        let width: Double
        let height: Double

        init(_ rect: CGRect) {
            x = rect.minX
            y = rect.minY
            width = rect.width
            height = rect.height
        }

        // Vision uses normalized coordinates, with the origin at the lower left
        // of the image after applying the request orientation.
        func uprightPixelRect(in image: ImageGeometry) -> CGRect {
            let w = Double(image.uprightPixelWidth)
            let h = Double(image.uprightPixelHeight)
            return CGRect(x: x * w, y: (1 - y - height) * h, width: width * w, height: height * h)
        }
    }

    struct Observation: Codable, Equatable, Sendable {
        static let alternativeLimit = 3
        let index: Int
        let box: Box
        let primary: Candidate?
        let alternatives: [Candidate]

        init(index: Int, box: Box, primary: Candidate?, alternatives: [Candidate]) {
            self.index = index
            self.box = box
            self.primary = primary
            self.alternatives = Array(alternatives.prefix(Self.alternativeLimit))
        }
    }

    struct ImageGeometry: Codable, Equatable, Sendable {
        let pixelWidth: Int
        let pixelHeight: Int
        let orientationEXIF: UInt32

        private var swapsAxes: Bool {
            switch CGImagePropertyOrientation(rawValue: orientationEXIF) {
            case .left, .right, .leftMirrored, .rightMirrored: true
            default: false
            }
        }

        var uprightPixelWidth: Int { swapsAxes ? pixelHeight : pixelWidth }
        var uprightPixelHeight: Int { swapsAxes ? pixelWidth : pixelHeight }
    }

    let mode: String
    let image: ImageGeometry
    let observations: [Observation]
    let visionDurationSeconds: Double
    let totalDurationSeconds: Double

    var text: String {
        observations.compactMap { $0.primary?.text }.joined(separator: "\n")
    }
}
