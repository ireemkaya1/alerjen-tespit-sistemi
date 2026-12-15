import Foundation
import ImageIO

@main
struct OCRResultTests {
    static func main() throws {
        let box = OCRResult.Box(CGRect(x: 0.125, y: 0.25, width: 0.25, height: 0.125))
        let right = geometry(.right)
        precondition(box.uprightPixelRect(in: right) == CGRect(x: 10, y: 100, width: 20, height: 20))
        let upright = geometry(.up)
        precondition(box.uprightPixelRect(in: upright) == CGRect(x: 20, y: 50, width: 40, height: 10))
        for orientation: CGImagePropertyOrientation in [.left, .leftMirrored, .rightMirrored] {
            precondition(geometry(orientation).uprightPixelWidth == 80)
            precondition(geometry(orientation).uprightPixelHeight == 160)
        }
        for orientation: CGImagePropertyOrientation in [.upMirrored, .down, .downMirrored] {
            precondition(geometry(orientation).uprightPixelWidth == 160)
            precondition(geometry(orientation).uprightPixelHeight == 80)
        }

        let options = (0..<5).map { OCRResult.Candidate(text: "Seçenek \($0)", confidence: 0.5) }
        let lines: [OCRResult.Observation] = [
            .init(index: 0, box: box, primary: .init(text: "Süt", confidence: 0.91), alternatives: options),
            .init(index: 1, box: box, primary: nil, alternatives: []),
            .init(index: 2, box: box, primary: .init(text: "", confidence: 0), alternatives: []),
            .init(index: 3, box: box, primary: .init(text: "SOYA", confidence: 0.12), alternatives: [options[4]])
        ]
        let result = OCRResult(mode: "grayscale", image: right, observations: lines,
                               visionDurationSeconds: 0.25, totalDurationSeconds: 0.45)
        precondition(result.text == "Süt\n\nSOYA")
        precondition(lines.map(\.alternatives.count) == [3, 0, 0, 1])
        precondition(lines[0].alternatives == Array(options.prefix(3)))
        let decoded = try JSONDecoder().decode(OCRResult.self, from: JSONEncoder().encode(result))
        precondition(decoded == result && decoded.text == result.text)
        let empty = OCRResult(mode: "original", image: upright, observations: [], visionDurationSeconds: 0,
                              totalDurationSeconds: 0)
        precondition(empty.text.isEmpty)
        print("PASS: OCR text compatibility, Vision geometry, candidate limits and JSON round trip")
    }

    static func geometry(_ orientation: CGImagePropertyOrientation) -> OCRResult.ImageGeometry {
        .init(pixelWidth: 160, pixelHeight: 80, orientationEXIF: orientation.rawValue)
    }
}
