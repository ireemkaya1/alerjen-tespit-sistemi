import Foundation

@main
struct RiskAssessmentLifecycleTests {
    static func main() throws {
        let url = URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json")
        let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: Data(contentsOf: url))
        try AllergenStore.validate(catalog)
        let service = RiskAssessmentService(catalog: catalog)
        let milk = AllergyProfile(allergenGroupIDs: ["milk"])
        let eggs = AllergyProfile(allergenGroupIDs: ["eggs"])
        let firstInspection = inspection(groupID: "milk", text: "Sentetik ilk etiket")
        let secondInspection = inspection(groupID: "eggs", text: "Sentetik ikinci etiket")
        var lifecycle = RiskAssessmentLifecycle()

        expect(lifecycle.outcome == nil && !lifecycle.isReading, "initial scan has no results")
        let first = begin(&lifecycle)
        expect(lifecycle.outcome == nil && lifecycle.isReading, "results hidden during OCR")
        expect(lifecycle.begin() == nil && lifecycle.isCurrent(first), "double tap does not replace the active run")
        lifecycle.complete(.inspected(firstInspection), for: first)
        expect(assessment(in: lifecycle, profile: milk, service: service)?.selectedGroups.map(\.status) == [.contains],
               "completed scan uses current profile")

        let edited = assessment(in: lifecycle, profile: eggs, service: service)
        expect(edited?.selectedGroups.map(\.groupID) == ["eggs"] && edited?.selectedGroups.map(\.status) == [.notDetected],
               "editing the profile recalculates the same completed scan")
        let deleted = assessment(in: lifecycle, profile: nil, service: service)
        let emptied = assessment(in: lifecycle, profile: AllergyProfile(), service: service)
        expect(deleted?.profileState == .notCreated && deleted?.selectedGroups.isEmpty == true,
               "deleting the profile clears personalized groups")
        expect(emptied?.profileState == .empty && emptied?.selectedGroups.isEmpty == true,
               "empty saved profile has its own result state")
        expect(deleted?.detections.first?.groupID == "milk", "profile deletion keeps general detections")
        guard case .profileUnavailable = lifecycle.outcome?.personalize(profile: .failure(CocoaError(.fileReadNoPermission)),
                                                                       using: service),
              case .loadingProfile = lifecycle.outcome?.personalize(profile: nil, using: service) else {
            preconditionFailure("A profile load error or pending load must not appear as a missing profile")
        }

        // A retry hides old data immediately and refuses stale completions regardless of their outcome.
        let oldRequest = begin(&lifecycle)
        expect(lifecycle.outcome == nil && lifecycle.isReading, "retry hides earlier scan while OCR runs")
        lifecycle.invalidate()
        expect(!lifecycle.isReading && lifecycle.isBusy && !lifecycle.isCurrent(oldRequest), "cancel hides results immediately")
        expect(lifecycle.begin() == nil, "no parallel OCR while cancelled work is returning")
        lifecycle.complete(.inspected(firstInspection), for: oldRequest)
        expect(lifecycle.outcome == nil && !lifecycle.isBusy, "cancelled OCR completion discards evidence and unlocks analysis")
        let latestRequest = begin(&lifecycle)
        lifecycle.complete(nil, for: oldRequest)
        expect(lifecycle.isCurrent(latestRequest), "stale cancellation leaves the current run alone")
        lifecycle.complete(.inspected(secondInspection), for: latestRequest)
        lifecycle.complete(.ocrFailed, for: oldRequest)
        expect(lifecycle.outcome?.inspection?.rawText == secondInspection.rawText && !lifecycle.isReading,
               "delayed failure cannot overwrite the current result")

        // A different photo and a mode change both invalidate via the same operation.
        lifecycle.invalidate()
        expect(lifecycle.outcome == nil && !lifecycle.isReading, "new photo clears the completed scan")
        let priorMode = begin(&lifecycle)
        lifecycle.invalidate()
        lifecycle.complete(.inspected(firstInspection), for: priorMode)
        expect(lifecycle.outcome == nil && !lifecycle.isReading, "late results from the previous mode are ignored")

        let cancelled = begin(&lifecycle)
        lifecycle.complete(nil, for: cancelled)
        expect(lifecycle.outcome == nil && !lifecycle.isReading, "cancelled scan cannot publish results")

        let failedDetection = RiskAssessmentLifecycle.Inspection(
            rawText: firstInspection.rawText, normalizedText: firstInspection.normalizedText,
            detections: [], detectionFailed: true, mlSuggestions: [:], mlFailed: false
        )
        for (outcome, expectedState) in [
            (RiskAssessmentLifecycle.Outcome.ocrFailed, RiskAssessmentInputState.ocrFailed),
            (.emptyOCR, .emptyOCR),
            (.inspected(failedDetection), .detectionFailed)
        ] {
            let request = begin(&lifecycle)
            lifecycle.complete(outcome, for: request)
            let result = assessment(in: lifecycle, profile: milk, service: service)
            expect(result?.inputState == expectedState && result?.selectedGroups.map(\.status) == [.unavailable],
                   "failed or empty input cannot result in not-detected or negative claim")
        }
        expect(lifecycle.outcome?.inspection?.rawText == firstInspection.rawText,
               "detector failure still permits OCR debugging")

        print("PASS: risk result invalidation, concurrent OCR, empty/failed input and live profile updates")
    }

    private static func begin(_ lifecycle: inout RiskAssessmentLifecycle) -> UUID {
        guard let request = lifecycle.begin() else { preconditionFailure("Expected analysis to be available") }
        return request
    }

    private static func assessment(in lifecycle: RiskAssessmentLifecycle, profile: AllergyProfile?,
                                   service: RiskAssessmentService) -> RiskAssessment? {
        guard case .assessed(let result) = lifecycle.outcome?.personalize(profile: .success(profile), using: service)
        else { return nil }
        return result
    }

    private static func inspection(groupID: String, text: String) -> RiskAssessmentLifecycle.Inspection {
        let evidence = AllergenEvidence(
            memberID: nil, term: "test", matchedText: "test", matchKind: .exact,
            range: NSRange(location: 0, length: 4), context: text, classification: .contains,
            contextClassification: nil, strength: .explicitStatement, reason: "Sentetik kanıt", sulfiteThreshold: nil
        )
        let detection = AllergenDetection(groupID: groupID, name: "Sentetik tespit", evidence: [evidence])
        return .init(rawText: text, normalizedText: text.lowercased(), detections: [detection],
                     detectionFailed: false, mlSuggestions: [:], mlFailed: false)
    }

    private static func expect(_ condition: Bool, _ message: String) {
        precondition(condition, message)
    }
}
