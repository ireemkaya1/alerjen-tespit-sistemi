import Foundation

enum RegionalEvidenceGuard {
    private struct Claim: Hashable {
        let group: String
        let member: String?
        let term: String
        let classification: AllergenClassification?
        let context: AllergenClassification?
        let threshold: SulfiteThreshold?
        let deterministic: Bool
    }

    static func preserves(_ existing: [AllergenDetection], in merged: [AllergenDetection]) -> Bool {
        let old = claims(existing)
        let new = claims(merged)
        guard old.allSatisfy({ new[$0.key, default: 0] >= $0.value }) else { return false }
        for group in existing where group.hasConflictingEvidence {
            guard merged.contains(where: { $0.id == group.id && $0.hasConflictingEvidence }) else { return false }
        }
        let fuzzy = existing.flatMap { group in
            group.evidence.filter { !$0.matchKind.isDeterministic }.map {
                Claim(group: group.id, member: $0.memberID, term: $0.term, classification: nil, context: nil,
                      threshold: nil, deterministic: false)
            }
        }
        for item in new.keys where item.classification != .unresolved && new[item, default: 0] > old[item, default: 0] {
            if fuzzy.contains(where: { $0.group == item.group && $0.member == item.member && $0.term == item.term }) {
                return false
            }
        }
        return true
    }

    private static func claims(_ detections: [AllergenDetection]) -> [Claim: Int] {
        var counts: [Claim: Int] = [:]
        for group in detections {
            for evidence in group.evidence where evidence.classification != .unresolved ||
                (group.hasConflictingEvidence && evidence.contextClassification != nil) {
                let key = Claim(group: group.id, member: evidence.memberID, term: evidence.term,
                                classification: evidence.classification, context: evidence.contextClassification,
                                threshold: evidence.sulfiteThreshold,
                                deterministic: evidence.matchKind.isDeterministic)
                counts[key, default: 0] += 1
            }
        }
        return counts
    }
}
