import Foundation
import CoreML

struct Fixture: Decodable {
    let text: String
    let probabilities: [Double]
    let prediction: String
}

func evidence(
    _ text: String,
    member: String? = nil,
    classification: AllergenClassification = .unresolved,
    contextClassification: AllergenClassification? = nil,
    match: AllergenMatchKind = .exact,
    sulfite: SulfiteThreshold? = nil
) -> AllergenEvidence {
    AllergenEvidence(
        memberID: member,
        term: "test",
        matchedText: "test",
        matchKind: match,
        range: NSRange(location: 0, length: 4),
        context: text,
        classification: classification,
        contextClassification: contextClassification,
        strength: .mention,
        reason: "Synthetic service test",
        sulfiteThreshold: sulfite
    )
}

func detection(
    _ group: String?,
    _ items: [AllergenEvidence]
) -> AllergenDetection {
    AllergenDetection(
        groupID: group,
        name: "Test",
        evidence: items
    )
}

@main
struct ContextMLServiceTests {

    static func main() throws {

        let root = URL(fileURLWithPath:
            NSHomeDirectory() + "/Desktop/dataset_web/ML_Final"
        )

        let modelURL = try MLModel.compileModel(
            at: root.appendingPathComponent(
                "AllergenContextClassifier.mlmodel"
            )
        )

        let service = try ContextMLService(
            configURL: URL(fileURLWithPath:
                "AlerjenTespitSistemi/Data/context_ml_config.json"
            ),
            modelURL: modelURL
        )

        let fixtures = try JSONDecoder().decode(
            [Fixture].self,
            from: Data(contentsOf: root.appendingPathComponent(
                "parity_fixtures.json"
            ))
        )

        guard let fixture = fixtures.first(where: {
            ($0.probabilities.max() ?? 0) >= 0.80
        }) else {
            fatalError("Uygun test örneği yok.")
        }

        let text = fixture.text

        let blocked: [(String, AllergenDetection)] = [
            ("Missing group",
             detection(nil, [evidence(text)])),

            ("Sulfite group",
             detection("sulfur-dioxide-sulfites", [
                evidence(text)
             ])),

            ("Existing contains",
             detection("milk", [
                evidence(text, classification: .contains)
             ])),

            ("Existing mayContain",
             detection("milk", [
                evidence(text, classification: .mayContain)
             ])),

            ("Negative claim",
             detection("milk", [
                evidence(text, classification: .negativeClaim)
             ])),

            ("Fuzzy match",
             detection("milk", [
                evidence(text, match: .fuzzy(distance: 1))
             ])),

            ("Context negative",
             detection("milk", [
                evidence(text, contextClassification: .negativeClaim)
             ])),

            ("Multiple members",
             detection("tree-nuts", [
                evidence(text, member: "hazelnut"),
                evidence(text, member: "pistachio")
             ])),

            ("Empty evidence",
             detection("milk", [])),

            ("Empty context",
             detection("milk", [evidence("")])),

            ("Sulfite threshold evidence",
             detection("milk", [
                evidence(text, sulfite: .unresolved)
             ]))
        ]

        for (name, item) in blocked {
            let result = try service.suggestion(for: item)
            precondition(result == nil, "FAILED: \(name)")
            print("PASS:", name)
        }

        var matched = 0
        var proposed = 0
        var abstained = 0

        for item in fixtures {

            let confidence = item.probabilities.max()!

            let result = try service.suggestion(
                for: detection("milk", [
                    evidence(item.text)
                ])
            )

            if confidence >= 0.75 {

                guard let result else {
                    fatalError("Expected suggestion missing.")
                }

                precondition(
                    result.classification.rawValue == item.prediction
                )

                precondition(
                    abs(result.confidence - confidence) <= 0.0001
                )

                proposed += 1

            } else {

                precondition(result == nil)
                abstained += 1
            }

            matched += 1
        }

        print("\nSERVICE TEST RESULTS")
        print("Guard tests:", blocked.count)
        print("Fixture matches:", matched)
        print("Suggestions:", proposed)
        print("Abstentions:", abstained)
        print("ALL CONTEXT ML SERVICE TESTS PASSED")
    }
}
