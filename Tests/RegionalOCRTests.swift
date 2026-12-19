import Foundation
import CoreGraphics

@main
struct RegionalOCRTests {
    static func main() {
        let rotated = OCRResult.ImageGeometry(pixelWidth: 2400, pixelHeight: 1600, orientationEXIF: 6)
        let mirrored = OCRResult.ImageGeometry(pixelWidth: 2400, pixelHeight: 1600, orientationEXIF: 5)
        let region = box(0, 0.125, 0.25, 0.125)
        let pixels = region.crop(in: rotated, padding: 8)!
        precondition(pixels == CGRect(x: 0, y: 292, width: 408, height: 316))
        precondition(region.crop(in: mirrored, padding: 8) == pixels)
        precondition(box(1.2, 0.2, 0.1, 0.1).crop(in: rotated, padding: 0) == nil)
        precondition(box(0.95, 0.95, 0.2, 0.3).crop(in: rotated, padding: 12)?.maxY == 2400)
        let mapped = OCRRegion.mapped(.init(CGRect(x: 0, y: 0, width: 1, height: 1)), from: pixels, to: rotated)
        precondition(abs(mapped.y * 2400 - pixels.minY) < 0.000_001)
        precondition(abs(mapped.width * 1600 - pixels.width) < 0.000_001)
        let quarter = OCRRegion.mapped(.init(CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)),
                                       from: pixels, to: rotated)
        precondition(abs(quarter.y - mapped.y) < 0.000_001)
        precondition(abs(quarter.x * 1600 - pixels.midX) < 0.000_001)

        let high = line(0, "Etikette önceki satır", 0.10)
        let missing = line(1, "İkinci parçanın metni", 0.135)
        let low = line(2, "Etikette sonraki satır", 0.17)
        let neighbors = [high, low]
        let proposals = [("original", [missing]), ("enhanced", [missing])]
        let proposed = RegionalConsensus.propose(baseline: neighbors, peers: proposals)!
        precondition(proposed.replaces == nil && proposed.insertBefore == 2)
        precondition(RegionalConsensus.merge([missing], proposal: proposed, into: neighbors) ==
                     "Etikette önceki satır\nİkinci parçanın metni\nEtikette sonraki satır")
        precondition(RegionalConsensus.merge([missing, missing], proposal: proposed, into: neighbors) == nil)
        precondition(RegionalConsensus.merge([missing], proposal: proposed, into: [high, missing, low]) == nil)
        precondition(RegionalConsensus.merge([line(0, missing.text, 0.74)], proposal: proposed, into: neighbors) == nil)
        precondition(RegionalConsensus.propose(baseline: [low, high], peers: proposals) == nil)
        precondition(RegionalConsensus.propose(baseline: neighbors,
            peers: [("original", [missing]), ("enhanced", [line(1, "Farklı satır metni", 0.135)])]) == nil)
        let typo = line(1, "İkinci parçanm metni", 0.135)
        precondition(RegionalConsensus.propose(baseline: [high, typo, low], peers: proposals)?.replaces == 1)

        let deterministic = claim(.contains, .exact)
        let uncertain = claim(.unresolved, .fuzzy(distance: 1))
        let negative = claim(.negativeClaim, .exact)
        precondition(RegionalEvidenceGuard.preserves([deterministic, negative], in: [deterministic, negative]))
        precondition(!RegionalEvidenceGuard.preserves([deterministic, deterministic], in: [deterministic]))
        precondition(!RegionalEvidenceGuard.preserves([uncertain], in: [deterministic]))
        precondition(!RegionalEvidenceGuard.preserves([negative], in: [deterministic]))
        let contrary = claim(.unresolved, .fuzzy(distance: 1), context: .negativeClaim)
        let mixed = AllergenDetection(groupID: "milk", name: "Süt", evidence: deterministic.evidence + contrary.evidence)
        let changed = AllergenDetection(groupID: "milk", name: "Süt", evidence: deterministic.evidence + negative.evidence)
        precondition(mixed.hasConflictingEvidence && changed.hasConflictingEvidence)
        precondition(!RegionalEvidenceGuard.preserves([mixed], in: [changed]))
        print("PASS: EXIF crop bounds, mapped regions, neighboring lines, duplicate and evidence guards")
    }

    static func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> OCRRegion {
        .init(CGRect(x: x, y: y, width: width, height: height))
    }

    static func line(_ index: Int, _ text: String, _ y: Double) -> OCRRegionalLine {
        .init(sourceIndex: index, text: text, region: box(0.2, y, 0.3, 0.024))
    }

    static func claim(_ classification: AllergenClassification, _ kind: AllergenMatchKind,
                      context: AllergenClassification? = nil) -> AllergenDetection {
        .init(groupID: "milk", name: "Süt", evidence: [
            .init(memberID: nil, term: "sut", matchedText: "sut", matchKind: kind,
                  range: NSRange(location: 0, length: 3), context: "", classification: classification,
                  contextClassification: context, strength: .mention, reason: "", sulfiteThreshold: nil)
        ])
    }
}
