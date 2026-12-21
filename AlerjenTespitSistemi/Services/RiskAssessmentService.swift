struct RiskAssessmentService {
    private let catalogGroupIDs: [String]

    init(catalog: AllergenCatalog) {
        catalogGroupIDs = catalog.allergens.sorted { $0.order < $1.order }.map(\.id)
    }

    func assess(
        profile: AllergyProfile?,
        inputState: RiskAssessmentInputState,
        detections: [AllergenDetection],
        mlSuggestions: [String: ContextMLSuggestion] = [:]
    ) -> RiskAssessment {
        let selectedIDs = profile?.allergenGroupIDs ?? []
        let detectionsByGroup = Dictionary(grouping: detections, by: \.groupID)
        let knownSelections = catalogGroupIDs.filter(selectedIDs.contains)
        let unknownSelections = selectedIDs.subtracting(catalogGroupIDs)

        let selectedGroups = (knownSelections + unknownSelections.sorted()).map { groupID in
            guard inputState == .ready, !unknownSelections.contains(groupID) else {
                return AllergenRiskAssessment(groupID: groupID, status: .unavailable,
                                              detections: [], mlSuggestion: nil)
            }
            let matches = detectionsByGroup[groupID] ?? []
            return AllergenRiskAssessment(groupID: groupID, status: status(for: matches),
                                          detections: matches, mlSuggestion: matches.isEmpty ? nil : mlSuggestions[groupID])
        }

        let profileState: RiskAssessmentProfileState = switch profile {
        case nil: .notCreated
        case .some: selectedIDs.isEmpty ? .empty : .configured
        }
        return RiskAssessment(profileState: profileState, inputState: inputState, selectedGroups: selectedGroups,
                              detections: detections, mlSuggestions: mlSuggestions)
    }

    private func status(for detections: [AllergenDetection]) -> RiskAssessmentStatus {
        guard let first = detections.first else { return .notDetected }
        // Reuse the detector's scope and conflict rules across all evidence for this group.
        let combined = AllergenDetection(groupID: first.groupID, name: first.name,
                                         evidence: detections.flatMap(\.evidence))
        if combined.hasConflictingEvidence { return .conflicting }

        switch combined.primaryClassification {
        case .contains: return .contains
        case .mayContain: return .mayContain
        case .unresolved: return .unresolved
        case .negativeClaim: return .negativeClaim
        }
    }
}
