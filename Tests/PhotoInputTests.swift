import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Run on iOS Simulator. The fixtures never open the camera or the photo library.
@main
struct PhotoInputTests {
    @MainActor
    static func main() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: 1440, height: 960)
        let fixture = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            ("Ingredients: milk, oats, salt" as NSString).draw(
                at: CGPoint(x: 80, y: 320),
                withAttributes: [.font: UIFont.systemFont(ofSize: 80), .foregroundColor: UIColor.black]
            )
        }
        guard let pixels = fixture.cgImage else { preconditionFailure("Fixture must have a CGImage") }
        let gallery = jpeg(pixels, orientation: .left)
        let cases: [(String, UIImage, UIImage.Orientation, CGImagePropertyOrientation)] = [
            ("camera portrait", UIImage(cgImage: pixels, scale: 1, orientation: .right), .right, .right),
            ("camera mirrored", UIImage(cgImage: pixels, scale: 1, orientation: .upMirrored), .upMirrored, .upMirrored),
            ("gallery JPEG with EXIF", gallery, .left, .left)
        ]
        for (source, input, orientation, exif) in cases {
            precondition(input.imageOrientation == orientation, "Invalid fixture orientation for \(source)")
            for mode in ImageMode.allCases {
                let preview = try await ImagePrep.process(input, mode: mode)
                if mode == .original {
                    precondition(preview === input, "Original mode must not render or re-encode the source image")
                }
                precondition(preview.cgImage?.width == pixels.width && preview.cgImage?.height == pixels.height &&
                             preview.imageOrientation == orientation, "Preview geometry changed for \(source), \(mode)")

                let result = try await OCR.recognizeDetailed(input, mode: mode, includeAlternatives: false)
                precondition(result.image.pixelWidth == pixels.width && result.image.pixelHeight == pixels.height &&
                             result.image.orientationEXIF == exif.rawValue, "OCR input geometry changed for \(source), \(mode)")
                print("PASS: \(source) / \(mode.rawValue) — original pixel dimensions and orientation")
            }
        }
        print("PASS: 9 photo input cases reached the existing Vision pipeline")
    }

    private static func jpeg(_ image: CGImage, orientation: CGImagePropertyOrientation) -> UIImage {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            preconditionFailure("Cannot create JPEG fixture")
        }
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation.rawValue] as CFDictionary)
        guard CGImageDestinationFinalize(destination), let image = UIImage(data: data as Data) else {
            preconditionFailure("Cannot decode JPEG fixture")
        }
        return image
    }
}
