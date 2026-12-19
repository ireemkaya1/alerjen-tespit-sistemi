import Foundation
import CoreGraphics

@main
struct OCRReadingOrderTests {
    static func main() {
        let mixedColumns = result([
            ("şeker ve kakao", 40, 120, 220, 30),
            ("Ingredients: with milk", 500, 80, 260, 30),
            ("İçindekiler: un", 40, 80, 210, 30),
            ("and salt", 500, 120, 180, 30)
        ])
        let columns = OCRReadingOrder.arrange(mixedColumns)
        precondition(columns.blocks == [[[2], [0]], [[1], [3]]])
        precondition(columns.text == "İçindekiler: un\nşeker ve kakao\n\nIngredients: with milk\nand salt")
        precondition(mixedColumns.text.hasPrefix("şeker ve kakao\nIngredients: with milk"))

        let sameRow = [
            ("şeker ve kakao", 218.0, 80.0, 145.0, 30.0),
            ("İçindekiler:", 40.0, 80.0, 170.0, 30.0),
            ("Ingredients: with milk", 390.0, 80.0, 240.0, 30.0),
            ("şeker", 700.0, 80.0, 118.0, 30.0)
        ]
        let layout = OCRReadingOrder.arrange(result(sameRow))
        precondition(layout.blocks == [[[1, 0]], [[2]], [[3]]])
        precondition(layout.text.hasPrefix("İçindekiler: şeker ve kakao\n\nIngredients: with milk"))
        precondition(OCRReadingOrder.arrange(result(sameRow, rotated: true)).text == layout.text)

        let distant = result([("şeker ve un", 40, 80, 210, 30), ("şeker ve kakao", 40, 210, 220, 30)])
        precondition(OCRReadingOrder.arrange(distant).text == "şeker ve un\n\nşeker ve kakao")

        let intervening = result([
            ("şeker ve kakao", 40, 140, 220, 30),
            ("Contains milk", 40, 110, 220, 30),
            ("şeker ve un", 40, 80, 210, 30)
        ])
        precondition(OCRReadingOrder.arrange(intervening).blocks == [[[0]], [[1]], [[2]]])

        let fallback = result([
            ("şeker ve kakao", 40, 120, 220, 30),
            ("90", 500, 60, 12, 45),
            ("İçindekiler: un", 40, 80, 210, 30),
            ("المكونات", 500, 80, 130, 30)
        ])
        let isolated = OCRReadingOrder.arrange(fallback)
        precondition(isolated.fallbackIndices == [1, 3])
        precondition(isolated.blocks.flatMap { $0.flatMap { $0 } } == [0, 1, 2, 3])
        precondition(OCRReadingOrder.arrange(result([])).text.isEmpty)
        print("PASS: row fragments, independent columns, language and paragraph boundaries, EXIF, fallback")
    }

    private static func result(
        _ entries: [(String, Double, Double, Double, Double)], rotated: Bool = false
    ) -> OCRResult {
        let geometry = OCRResult.ImageGeometry(pixelWidth: rotated ? 800 : 1000,
                                               pixelHeight: rotated ? 1000 : 800, orientationEXIF: rotated ? 6 : 1)
        let observations = entries.enumerated().map { i, entry in
            let (text, x, y, width, height) = entry
            let box = CGRect(x: x / 1000, y: 1 - (y + height) / 800, width: width / 1000, height: height / 800)
            return OCRResult.Observation(index: i, box: .init(box), primary: .init(text: text, confidence: 0.1),
                                         alternatives: [])
        }
        return OCRResult(mode: "original", image: geometry, observations: observations, visionDurationSeconds: 0,
                         totalDurationSeconds: 0)
    }
}
