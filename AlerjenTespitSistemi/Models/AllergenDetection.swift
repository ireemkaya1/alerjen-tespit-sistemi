import Foundation

enum AllergenClassification: String, Hashable, Sendable, CaseIterable {
    case contains
    case mayContain
    case negativeClaim
    case unresolved

    var title: String {
        switch self {
        case .contains: "İçeriyor"
        case .mayContain: "İçerebilir"
        case .negativeClaim: "İçermediği beyan ediliyor"
        case .unresolved: "Belirsiz"
        }
    }
}

enum AllergenEvidenceStrength: Int, Sendable {
    case mention
    case ingredientList
    case explicitStatement
}

enum SulfiteThreshold: Sendable {
    case unresolved
    case atOrBelow
    case exceeded
}

enum AllergenMatchKind: Equatable, Sendable {
    case exact
    case wordBoundary
    case fuzzy(distance: Int)

    var isDeterministic: Bool {
        switch self {
        case .exact, .wordBoundary: true
        case .fuzzy: false
        }
    }
}

struct AllergenEvidence: Identifiable, Sendable {
    let memberID: String?
    let term: String
    let matchedText: String
    let matchKind: AllergenMatchKind
    // UTF-16 offsets in the supplied normalized OCR text.
    let range: NSRange
    let context: String
    let classification: AllergenClassification
    let contextClassification: AllergenClassification?
    let strength: AllergenEvidenceStrength
    let reason: String
    let sulfiteThreshold: SulfiteThreshold?

    var id: Int { range.location }
}

struct AllergenDetection: Identifiable, Sendable {
    let groupID: String?
    let name: String
    let evidence: [AllergenEvidence]

    var id: String { groupID ?? "unidentified" }

    var primaryClassification: AllergenClassification {
        let precedence: [AllergenClassification] = [.contains, .mayContain, .negativeClaim, .unresolved]
        return precedence.first { classification in
            evidence.contains {
                $0.classification == classification && (classification != .negativeClaim || $0.memberID == nil)
            }
        } ?? .unresolved
    }

    var hasConflictingEvidence: Bool {
        let negativeClaims = evidence.filter {
            ($0.contextClassification ?? $0.classification) == .negativeClaim
        }
        return evidence.contains { positive in
            let context = positive.contextClassification ?? positive.classification
            guard context == .contains || context == .mayContain else { return false }
            return negativeClaims.contains { negative in
                (positive.matchKind.isDeterministic || negative.matchKind.isDeterministic) &&
                (negative.memberID == nil || positive.memberID == negative.memberID) &&
                (positive.memberID != "lactose" || negative.memberID == "lactose")
            }
        }
    }

    var summary: String {
        let title = primaryClassification.title
        return hasConflictingEvidence ? "\(title) · Çelişkili beyan" : title
    }
}
