import Foundation
import CoreGraphics
import CoreImage
import UIKit

struct RegionalOCR {
    struct Reading: Codable {
        let requestedRegion: OCRRegion
        let pixelCrop: OCRRegion
        let parentGeometry: OCRResult.ImageGeometry
        let outputWidth: Int
        let outputHeight: Int
        let mode: String
        let scale: Double
        let paddingPixels: Double
        let lines: [OCRRegionalLine]
        let visionSeconds: Double
        let elapsedSeconds: Double
    }

    enum CropError: Error { case invalidCrop }
    private static let context = CIContext()

    static func read(_ image: UIImage, geometry: OCRResult.ImageGeometry, region: OCRRegion,
                     padding: CGFloat, scale: Double, mode: ImageMode) async throws -> Reading {
        let clock = ContinuousClock()
        let start = clock.now
        guard let source = image.cgImage, let crop = region.crop(in: geometry, padding: padding),
              scale.isFinite, scale >= 1, scale <= 2 else { throw CropError.invalidCrop }
        let upright = CIImage(cgImage: source).oriented(forExifOrientation: Int32(geometry.orientationEXIF))
        let bottomLeft = CGRect(x: crop.minX + upright.extent.minX,
                                y: upright.extent.maxY - crop.maxY, width: crop.width, height: crop.height)
        let output = upright.cropped(to: bottomLeft)
            .transformed(by: CGAffineTransform(translationX: -bottomLeft.minX, y: -bottomLeft.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cropped = context.createCGImage(output, from: output.extent) else { throw CropError.invalidCrop }
        let result = try await OCR.recognizeDetailed(UIImage(cgImage: cropped, scale: 1, orientation: .up),
                                                    mode: mode, includeAlternatives: false)
        let lines = result.observations.compactMap { o in
            o.primary.map { OCRRegionalLine(sourceIndex: o.index, text: $0.text,
                                            region: .mapped(o.box, from: crop, to: geometry)) }
        }
        return Reading(requestedRegion: region, pixelCrop: OCRRegion(crop), parentGeometry: geometry,
                       outputWidth: cropped.width, outputHeight: cropped.height, mode: mode.rawValue, scale: scale,
                       paddingPixels: padding, lines: lines, visionSeconds: result.visionDurationSeconds,
                       elapsedSeconds: duration(start.duration(to: clock.now)))
    }

    static func duration(_ time: Duration) -> Double {
        let parts = time.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
