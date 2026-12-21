import Foundation

struct RiskAssessmentLifecycle {
    struct Inspection {
        let rawText: String
        let normalizedText: String
        let detections: [AllergenDetection]
        let detectionFailed: Bool
        let mlSuggestions: [String: ContextMLSuggestion]
        let mlFailed: Bool
    }

    enum Personalization {
        case loadingProfile
        case profileUnavailable
        case assessed(RiskAssessment)
    }

    enum Outcome {
        case ocrFailed
        case emptyOCR
        case inspected(Inspection)

        var inspection: Inspection? {
            guard case .inspected(let inspection) = self else { return nil }
            return inspection
        }

        var inputState: RiskAssessmentInputState {
            switch self {
            case .ocrFailed: .ocrFailed
            case .emptyOCR: .emptyOCR
            case .inspected(let inspection):
                RiskAssessmentInputState(recognizedText: inspection.rawText, detectionFailed: inspection.detectionFailed)
            }
        }

        func personalize(profile: Result<AllergyProfile?, Error>?, using service: RiskAssessmentService?) -> Personalization {
            switch profile {
            case nil:
                return .loadingProfile
            case .failure:
                return .profileUnavailable
            case .success(let profile):
                guard let service else { return .profileUnavailable }
                return .assessed(service.assess(profile: profile, inputState: inputState,
                                                detections: inspection?.detections ?? [],
                                                mlSuggestions: inspection?.mlSuggestions ?? [:]))
            }
        }
    }

    private(set) var outcome: Outcome?
    private var currentRequest: UUID?

    var isReading: Bool { currentRequest != nil }

    mutating func begin() -> UUID {
        let request = UUID()
        outcome = nil
        currentRequest = request
        return request
    }

    func isCurrent(_ request: UUID) -> Bool {
        currentRequest == request
    }

    mutating func complete(_ outcome: Outcome, for request: UUID) {
        guard isCurrent(request) else { return }
        currentRequest = nil
        self.outcome = outcome
    }

    mutating func cancel(_ request: UUID) {
        guard isCurrent(request) else { return }
        invalidate()
    }

    mutating func invalidate() {
        currentRequest = nil
        outcome = nil
    }
}
