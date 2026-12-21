import Foundation

@main
struct RiskAssessmentTests {
    static func main() throws {
        let url = URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json")
        let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: Data(contentsOf: url))
        try AllergenStore.validate(catalog)
        let service = RiskAssessmentService(catalog: catalog)
        let ready = RiskAssessmentInputState(recognizedText: "Sentetik etiket metni")
        let milkProfile = AllergyProfile(allergenGroupIDs: ["milk"])
        let milk = detection("milk", [.contains])
        let eggs = detection("eggs", [.mayContain])

        for (classification, status) in [
            (AllergenClassification.contains, RiskAssessmentStatus.contains),
            (.mayContain, .mayContain),
            (.unresolved, .unresolved),
            (.negativeClaim, .negativeClaim)
        ] {
            let result = service.assess(profile: milkProfile, inputState: ready,
                                        detections: [detection("milk", [classification])])
            expect(result.selectedGroups.map(\.status) == [status], "group classification \(classification)")
            expect(result.selectedGroups.first?.detections.first?.primaryClassification == classification,
                   "original rule-based classification preserved")
        }

        let conflict = detection("milk", [.contains, .negativeClaim, .mayContain])
        let conflicted = service.assess(profile: milkProfile, inputState: ready, detections: [conflict])
        let groupedConflict = conflicted.selectedGroups.first
        expect(groupedConflict?.status == .conflicting, "conflict wins over summary precedence")
        expect(groupedConflict?.detections.first?.primaryClassification == .contains, "positive classification survives conflict")
        expect(groupedConflict?.detections.first?.hasConflictingEvidence == true, "original conflict survives")
        expect(groupedConflict?.detections.first?.evidence.map(\.classification) == [.contains, .negativeClaim, .mayContain],
               "all conflict evidence survives in its original order")
        expect(groupedConflict?.detections.first?.evidence.last?.range == NSRange(location: 20, length: 4),
               "original evidence offsets survive")
        let split = [milk, detection("milk", [.negativeClaim])]
        let splitConflict = service.assess(profile: milkProfile, inputState: ready, detections: split)
        expect(splitConflict.selectedGroups.first?.status == .conflicting, "same group across separate detections still conflicts")
        expect(splitConflict.selectedGroups.first?.detections.count == 2, "separate source detections preserved")

        let notFound = service.assess(profile: milkProfile, inputState: ready, detections: [eggs])
        expect(notFound.selectedGroups.first?.status == .notDetected, "not found is distinct from negative claim")
        expect(notFound.selectedGroups.first?.detections.isEmpty == true, "unselected evidence not attached to selected group")
        expect(notFound.detections.map(\.groupID) == ["eggs"], "unselected detection retained in whole-scan results")
        let noDetections = service.assess(profile: milkProfile, inputState: ready, detections: [])
        expect(noDetections.selectedGroups.map(\.status) == [.notDetected], "completed scan can have zero matches")

        let multi = service.assess(profile: AllergyProfile(allergenGroupIDs: ["milk", "eggs", "sesame"]),
                                   inputState: ready, detections: [milk, eggs])
        expect(multi.profileState == .configured, "nonempty profile")
        expect(multi.selectedGroups.map(\.groupID) == ["eggs", "milk", "sesame"], "one row per selection in catalog order")
        expect(multi.selectedGroups.map(\.status) == [.mayContain, .contains, .notDetected], "independent group results")
        expect(multi.detections.map(\.groupID) == ["milk", "eggs"], "whole-scan detection order unchanged")

        let absent = service.assess(profile: nil, inputState: ready, detections: [milk])
        let empty = service.assess(profile: AllergyProfile(), inputState: ready, detections: [milk])
        expect(absent.profileState == .notCreated && empty.profileState == .empty, "absent profile differs from explicitly empty")
        expect(absent.selectedGroups.isEmpty && empty.selectedGroups.isEmpty, "neither adds a personalized result")
        expect(absent.detections.first?.groupID == "milk" && empty.detections.first?.groupID == "milk",
               "general detection remains available regardless of profile state")

        let emptyOCR = RiskAssessmentInputState(recognizedText: " \n\t ")
        let failedDetection = RiskAssessmentInputState(recognizedText: "Sentetik metin", detectionFailed: true)
        expect(emptyOCR == .emptyOCR && failedDetection == .detectionFailed, "scan outcome distinguishes blank OCR and detection failure")
        let advisory = ContextMLSuggestion(classification: .contains, confidence: 0.91)
        for input: RiskAssessmentInputState in [.ocrNotPerformed, .ocrFailed, emptyOCR, failedDetection] {
            let unavailable = service.assess(profile: milkProfile, inputState: input, detections: [milk],
                                             mlSuggestions: ["milk": advisory])
            expect(unavailable.inputState == input, "original scan outcome retained")
            expect(unavailable.selectedGroups.map(\.status) == [.unavailable], "invalid scan cannot assess selected groups")
            expect(unavailable.selectedGroups.first?.detections.isEmpty == true &&
                   unavailable.selectedGroups.first?.mlSuggestion == nil, "invalid scan never attaches stale evidence or advice")
        }

        let unresolved = detection("milk", [.unresolved])
        let advisoryOnly = service.assess(profile: milkProfile, inputState: ready, detections: [unresolved],
                                          mlSuggestions: ["milk": advisory])
        expect(advisoryOnly.selectedGroups.first?.status == .unresolved, "ML cannot promote unresolved rule evidence")
        expect(advisoryOnly.selectedGroups.first?.mlSuggestion?.classification == .contains &&
               advisoryOnly.selectedGroups.first?.mlSuggestion?.confidence == 0.91, "ML proposal retained separately")
        let opposingAdvisory = service.assess(profile: milkProfile, inputState: ready, detections: [milk],
                                              mlSuggestions: ["milk": .init(classification: .mayContain, confidence: 0.99)])
        expect(opposingAdvisory.selectedGroups.first?.status == .contains, "ML cannot replace a definite rule outcome")
        let noEvidenceAdvisory = service.assess(profile: milkProfile, inputState: ready, detections: [],
                                                mlSuggestions: ["milk": advisory])
        expect(noEvidenceAdvisory.selectedGroups.first?.status == .notDetected &&
               noEvidenceAdvisory.selectedGroups.first?.mlSuggestion == nil &&
               noEvidenceAdvisory.mlSuggestions["milk"]?.classification == .contains, "ML cannot create a detection")

        let lactoseOnly = AllergenDetection(groupID: "milk", name: "Sentetik süt",
                                           evidence: [evidence(.negativeClaim, memberID: "lactose")])
        let limited = service.assess(profile: milkProfile, inputState: ready, detections: [lactoseOnly])
        expect(limited.selectedGroups.first?.status == .unresolved, "member negative cannot become group negative")
        expect(limited.selectedGroups.first?.detections.first?.evidence.first?.memberID == "lactose" &&
               limited.selectedGroups.first?.detections.first?.evidence.first?.classification == .negativeClaim,
               "member negative preserved verbatim")
        let differentMember = AllergenDetection(groupID: "milk", name: "Sentetik süt",
                                                evidence: [evidence(.contains, memberID: "whey"),
                                                           evidence(.negativeClaim, memberID: "lactose", offset: 10)])
        let sameMember = AllergenDetection(groupID: "milk", name: "Sentetik süt",
                                           evidence: [evidence(.contains, memberID: "lactose"),
                                                      evidence(.negativeClaim, memberID: "lactose", offset: 10)])
        expect(service.assess(profile: milkProfile, inputState: ready, detections: [differentMember])
            .selectedGroups.first?.status == .contains, "a scoped negative does not hide a different member's presence")
        expect(service.assess(profile: milkProfile, inputState: ready, detections: [sameMember])
            .selectedGroups.first?.status == .conflicting, "same-member conflict uses detector semantics")

        let nuts = AllergyProfile(allergenGroupIDs: ["peanuts", "tree-nuts"])
        let unidentified = service.assess(profile: nuts, inputState: ready, detections: [detection(nil, [.unresolved])])
        expect(unidentified.selectedGroups.map(\.status) == [.notDetected, .notDetected], "unknown group is never assigned")
        expect(unidentified.detections.count == 1 && unidentified.detections.first?.groupID == nil,
               "unidentified evidence remains in whole-scan results")
        let unknown = service.assess(profile: AllergyProfile(allergenGroupIDs: ["unknown"]), inputState: ready,
                                     detections: [detection("unknown", [.contains])])
        expect(unknown.selectedGroups.map(\.status) == [.unavailable], "unknown selected ID cannot bypass catalog validation")

        print("PASS: personalized risk evidence, scan failures, profile states, scoped claims and ML isolation")
    }

    private static func detection(_ groupID: String?, _ classifications: [AllergenClassification]) -> AllergenDetection {
        AllergenDetection(groupID: groupID, name: "Sentetik tespit",
                          evidence: classifications.enumerated().map { evidence($0.element, offset: $0.offset * 10) })
    }

    private static func evidence(_ classification: AllergenClassification, memberID: String? = nil,
                                 offset: Int = 0) -> AllergenEvidence {
        AllergenEvidence(memberID: memberID, term: "test", matchedText: "test", matchKind: .exact,
                         range: NSRange(location: offset, length: 4), context: "Sentetik bağlam",
                         classification: classification, contextClassification: nil, strength: .explicitStatement,
                         reason: "Sentetik kanıt", sulfiteThreshold: nil)
    }

    private static func expect(_ condition: Bool, _ message: String) {
        precondition(condition, message)
    }
}
