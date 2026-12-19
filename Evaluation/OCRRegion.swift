import Foundation
import CoreGraphics

/// Top-left normalized coordinates in EXIF-upright space.
nonisolated struct OCRRegion: Codable, Equatable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(_ rect: CGRect) {
        x = rect.origin.x
        y = rect.origin.y
        width = rect.width
        height = rect.height
    }

    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    func crop(in image: OCRResult.ImageGeometry, padding: CGFloat) -> CGRect? {
        guard [x, y, width, height, padding].allSatisfy(\.isFinite),
              width > 0, height > 0, padding >= 0,
              image.uprightPixelWidth > 0, image.uprightPixelHeight > 0 else { return nil }
        let w = CGFloat(image.uprightPixelWidth), h = CGFloat(image.uprightPixelHeight)
        let bounds = CGRect(x: 0, y: 0, width: w, height: h)
        let requested = CGRect(x: x * w, y: y * h, width: width * w, height: height * h)
            .insetBy(dx: -padding, dy: -padding).integral.intersection(bounds)
        return requested.isNull || requested.isEmpty ? nil : requested
    }

    static func normalized(_ box: OCRResult.Box, in image: OCRResult.ImageGeometry) -> Self {
        let pixels = box.uprightPixelRect(in: image)
        let w = CGFloat(image.uprightPixelWidth), h = CGFloat(image.uprightPixelHeight)
        return Self(CGRect(x: pixels.minX / w, y: pixels.minY / h, width: pixels.width / w, height: pixels.height / h))
    }

    static func mapped(_ box: OCRResult.Box, from crop: CGRect, to image: OCRResult.ImageGeometry) -> Self {
        let w = CGFloat(image.uprightPixelWidth), h = CGFloat(image.uprightPixelHeight)
        return Self(CGRect(x: (crop.minX + box.x * crop.width) / w,
                           y: (crop.minY + (1 - box.y - box.height) * crop.height) / h,
                           width: box.width * crop.width / w, height: box.height * crop.height / h))
    }

    func overlap(_ other: Self) -> CGFloat {
        let intersection = rect.intersection(other.rect)
        if intersection.isNull { return 0 }
        let area = intersection.width * intersection.height
        return area / (width * height + other.width * other.height - area)
    }
}

nonisolated struct OCRRegionalLine: Codable, Equatable {
    let sourceIndex: Int
    let text: String
    let region: OCRRegion
}

struct RegionalConsensus {
    struct Proposal: Codable {
        let line: OCRRegionalLine
        let support: [String]
        let insertBefore: Int?
        let replaces: Int?
    }

    static func lines(_ result: OCRResult) -> [OCRRegionalLine] {
        result.observations.compactMap { o in
            guard let text = o.primary?.text else { return nil }
            return OCRRegionalLine(sourceIndex: o.index, text: text, region: .normalized(o.box, in: result.image))
        }
    }

    static func propose(baseline: [OCRRegionalLine], peers: [(String, [OCRRegionalLine])]) -> Proposal? {
        guard peers.count == 2 else { return nil }
        var replacement: Proposal?
        for candidate in peers[0].1 {
            let key = TextPrep.normalize(candidate.text)
            let box = candidate.region.rect
            guard key.count >= 12, key.contains(where: \.isLetter), box.width >= 3 * box.height,
                  box.height >= 0.004, box.height <= 0.09,
                  peers[1].1.contains(where: { candidate.region.overlap($0.region) >= 0.45 && TextPrep.normalize($0.text) == key })
            else { continue }

            let overlapping = baseline.filter { candidate.region.overlap($0.region) > 0.15 }
            let support = peers.map(\.0)
            if overlapping.isEmpty {
                for (upper, lower) in zip(baseline, baseline.dropFirst()) {
                    let a = upper.region.rect, b = lower.region.rect
                    let h = max(a.height, b.height, box.height)
                    let intersection = min(a.maxX, b.maxX, box.maxX) - max(a.minX, b.minX, box.minX)
                    let alignment = intersection > 0.50 * min(a.width, b.width, box.width)
                    guard alignment, a.midY < box.midY, box.midY < b.midY,
                          box.midY - a.midY <= 2.6 * h, b.midY - box.midY <= 2.6 * h else { continue }
                    return Proposal(line: candidate, support: support, insertBefore: lower.sourceIndex, replaces: nil)
                }
            } else if replacement == nil, overlapping.count == 1, let original = overlapping.first,
                      candidate.region.overlap(original.region) >= 0.6, TextPrep.normalize(original.text) != key,
                      abs(original.text.count - candidate.text.count) <= max(4, candidate.text.count / 6) {
                replacement = Proposal(line: candidate, support: support, insertBefore: nil, replaces: original.sourceIndex)
            }
        }
        return replacement
    }

    static func merge(_ regional: [OCRRegionalLine], proposal: Proposal, into baseline: [OCRRegionalLine]) -> String? {
        let key = TextPrep.normalize(proposal.line.text)
        let matches = regional.filter { $0.region.overlap(proposal.line.region) >= 0.4 && TextPrep.normalize($0.text) == key }
        guard matches.count == 1, let match = matches.first,
              !baseline.contains(where: {
                  $0.sourceIndex != proposal.replaces && $0.region.overlap(match.region) >= 0.25 &&
                      TextPrep.normalize($0.text) == key
              }) else { return nil }
        var output = baseline.map(\.text)
        if let replaced = proposal.replaces, let i = baseline.firstIndex(where: { $0.sourceIndex == replaced }) {
            output[i] = match.text
        } else if let before = proposal.insertBefore, let i = baseline.firstIndex(where: { $0.sourceIndex == before }) {
            output.insert(match.text, at: i)
        } else {
            return nil
        }
        return output.joined(separator: "\n")
    }
}
