import Foundation
import CoreGraphics

/// Experimental layout derived from Vision boxes. Observation indices refer to the untouched source.
struct OCRReadingOrder {
    struct Layout: Codable {
        let blocks: [[[Int]]]
        let fallbackIndices: [Int]
        let text: String
    }

    private enum Language: Hashable { case turkish, english, french, unsupported }

    private struct Line {
        var indices: [Int]
        var parts: [String]
        var box: CGRect
        var language: Language?
        let startsSection: Bool
        let usable: Bool
        var firstIndex: Int { indices.min()! }
    }

    static func arrange(_ result: OCRResult) -> Layout {
        var blocks: [[Line]] = []
        var pending: [Line] = []
        var fallback: [Int] = []
        for observation in result.observations {
            guard let text = observation.primary?.text else { continue }
            let box = observation.box.uprightPixelRect(in: result.image)
            let language = language(of: text)
            let usable = !box.isEmpty && box.width.isFinite && box.height.isFinite &&
                box.midX.isFinite && box.midY.isFinite && box.width >= 1.25 * box.height &&
                text.contains(where: \.isLetter) && !text.contains("\n") && language != .unsupported
            let line = Line(indices: [observation.index], parts: [text], box: box, language: language,
                            startsSection: isSection(text), usable: usable)
            if usable {
                pending.append(line)
            } else {
                blocks += arrangeBand(pending)
                pending.removeAll(keepingCapacity: true)
                blocks.append([line])
                fallback.append(observation.index)
            }
        }
        blocks += arrangeBand(pending)

        let text = blocks.enumerated().map { offset, block in
            let prefix = offset > 0 && isBoundary(blocks[offset - 1], block) ? "\n" : ""
            return prefix + block.map { $0.parts.joined(separator: " ") }.joined(separator: "\n")
        }.joined(separator: "\n")
        return Layout(blocks: blocks.map { $0.map(\.indices) }, fallbackIndices: fallback, text: text)
    }

    private static func arrangeBand(_ fragments: [Line]) -> [[Line]] {
        var lines: [Line] = []
        for fragment in fragments.sorted(by: { $0.box.minX == $1.box.minX
            ? $0.firstIndex < $1.firstIndex : $0.box.minX < $1.box.minX }) {
            let neighbors = lines.indices.filter { sameLine(lines[$0], fragment) }
            if neighbors.count == 1, let i = neighbors.first {
                lines[i].indices += fragment.indices
                lines[i].parts += fragment.parts
                lines[i].box = lines[i].box.union(fragment.box)
            } else {
                lines.append(fragment)
            }
        }
        lines.sort { $0.box.midY == $1.box.midY
            ? $0.firstIndex < $1.firstIndex : $0.box.midY < $1.box.midY }

        // Only unambiguous nearest vertical neighbors may link. A column spanning
        // heading or two competing columns cannot attract multiple successors.
        let below = lines.indices.map { i in
            nearest(from: lines[i], among: lines.dropFirst(i + 1), in: lines, below: true)
        }
        let above = lines.indices.map { i in
            nearest(from: lines[i], among: lines.prefix(i), in: lines, below: false)
        }
        var blocks: [[Line]] = []
        var membership: [Int: Int] = [:]
        for (i, line) in lines.enumerated() {
            if let predecessor = above[i], let p = lines.indices.first(where: { lines[$0].firstIndex == predecessor }),
               below[p] == line.firstIndex, let b = membership[predecessor],
               (line.language == nil || !blocks[b].contains { $0.language != nil && $0.language != line.language }) {
                blocks[b].append(line)
                membership[line.firstIndex] = b
            } else {
                membership[line.firstIndex] = blocks.count
                blocks.append([line])
            }
        }
        return blocks.sorted { $0.map(\.firstIndex).min()! < $1.map(\.firstIndex).min()! }
    }

    private static func sameLine(_ left: Line, _ right: Line) -> Bool {
        // Unknown-language fragments stay separate. This also protects short table cells.
        guard let language = left.language, language == right.language, !right.startsSection else { return false }
        let a = left.box, b = right.box
        let scale = min(a.height, b.height)
        let gap = b.minX - a.maxX
        let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        return max(a.height, b.height) <= 1.5 * scale && overlap >= 0.65 * scale &&
            abs(a.midY - b.midY) <= 0.32 * scale && gap >= -0.08 * scale && gap <= 0.85 * scale
    }

    private static func nearest(from line: Line, among candidates: ArraySlice<Line>, in band: [Line],
                                below: Bool) -> Int? {
        let scored = candidates.compactMap { candidate -> (id: Int, distance: CGFloat)? in
            let upper = below ? line : candidate
            let lower = below ? candidate : line
            guard !lower.startsSection,
                  upper.language == nil || lower.language == nil || upper.language == lower.language else { return nil }
            let a = upper.box, b = lower.box
            let scale = max(a.height, b.height)
            let gap = b.minY - a.maxY
            let overlap = min(a.maxX, b.maxX) - max(a.minX, b.minX)
            let aligned = abs(a.minX - b.minX) <= 1.1 * scale || abs(a.midX - b.midX) <= 1.25 * scale
            guard min(a.height, b.height) >= 0.55 * scale,
                  b.midY - a.midY >= 0.55 * scale, (-0.35 * scale...1.15 * scale).contains(gap),
                  overlap >= 0.60 * min(a.width, b.width), aligned,
                  !crossesLine(from: upper, to: lower, in: band) else { return nil }
            return (candidate.firstIndex, abs(b.midY - a.midY) / scale)
        }.sorted { $0.distance < $1.distance }
        guard let best = scored.first else { return nil }
        if scored.count > 1, scored[1].distance - best.distance < 0.28 { return nil }
        return best.id
    }

    private static func crossesLine(from upper: Line, to lower: Line, in band: [Line]) -> Bool {
        let first = min(upper.firstIndex, lower.firstIndex)
        let last = max(upper.firstIndex, lower.firstIndex)
        return band.contains { other in
            guard other.firstIndex != upper.firstIndex, other.firstIndex != lower.firstIndex else { return false }
            let physicallyBetween = other.box.midY > upper.box.midY && other.box.midY < lower.box.midY
            let betweenInVision = (first..<last).contains(other.firstIndex)
            guard physicallyBetween || betweenInVision else { return false }
            // Skip interleaved text only when it is in a separate horizontal lane.
            return [upper.box, lower.box].contains { endpoint in
                let overlap = min(endpoint.maxX, other.box.maxX) - max(endpoint.minX, other.box.minX)
                return overlap >= 0.45 * min(endpoint.width, other.box.width)
            }
        }
    }

    private static func isBoundary(_ left: [Line], _ right: [Line]) -> Bool {
        let a = left.last!, b = right.first!
        if b.startsSection { return true }
        let leftLanguage = left.compactMap(\.language).first
        let rightLanguage = right.compactMap(\.language).first
        if let leftLanguage, let rightLanguage, leftLanguage != rightLanguage { return true }
        guard a.usable, b.usable else { return false }
        let horizontalGap = max(a.box.minX, b.box.minX) - min(a.box.maxX, b.box.maxX)
        let verticalGap = max(a.box.minY, b.box.minY) - min(a.box.maxY, b.box.maxY)
        let h = max(a.box.height, b.box.height)
        return horizontalGap > 1.25 * h || verticalGap > 1.65 * h
    }

    private static func isSection(_ text: String) -> Bool {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "tr_TR")).replacingOccurrences(of: "ı", with: "i")
        return ["içindekiler", "icindekiler", "ingredients", "ingrédients", "nutrition facts",
                "besin ögeleri", "enerji ve besin", "alerjen uyarisi", "allergen warning",
                "kullanim ve saklama", "conditions of usage", "eser miktarda", "iz miktarda"].contains { s.hasPrefix($0) }
    }

    private static func language(of text: String) -> Language? {
        let lowercase = text.lowercased(with: Locale(identifier: "tr_TR"))
        let tokens = Set(lowercase.split { !$0.isLetter }.map(String.init))
        if text.unicodeScalars.contains(where: { (0x0590...0x08FF).contains($0.value) ||
            (0x0370...0x052F).contains($0.value) || (0x3040...0x9FFF).contains($0.value) }) {
            return .unsupported
        }
        var found: Set<Language> = []
        if text.contains(where: { "çğıöşüÇĞİÖŞÜ".contains($0) }) ||
            !tokens.isDisjoint(with: ["icindekiler", "alerjen", "icerir", "icerebilir", "saklama", "tuz", "ürün", "içindekiler"]) {
            found.insert(.turkish)
        }
        if !tokens.isDisjoint(with: ["ıngredients", "ingredients", "and", "with", "contains", "warning", "whey", "nutrition", "storage"]) {
            found.insert(.english)
        }
        if !tokens.isDisjoint(with: ["ingrédients", "avertissement", "farine", "contient"]) { found.insert(.french) }
        if found.count > 1 { return .unsupported }
        return found.first
    }
}
