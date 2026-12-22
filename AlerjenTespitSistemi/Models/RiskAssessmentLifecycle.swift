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

    private enum Activity {
        case reading(UUID)
        case cancelling(UUID)
    }

    private(set) var outcome: Outcome?
    private var activity: Activity?

    var isReading: Bool {
        if case .reading = activity { return true }
        return false
    }

    var isBusy: Bool { activity != nil }

    mutating func begin() -> UUID? {
        guard !isBusy else { return nil }
        let request = UUID()
        outcome = nil
        activity = .reading(request)
        return request
    }

    func isCurrent(_ request: UUID) -> Bool {
        guard case .reading(let current) = activity else { return false }
        return current == request
    }

    mutating func complete(_ outcome: Outcome?, for request: UUID) {
        switch activity {
        case .reading(let current) where current == request:
            activity = nil
            self.outcome = outcome
        case .cancelling(let current) where current == request:
            // Keep the work slot occupied until the cancelled OCR has actually returned.
            activity = nil
        default:
            break
        }
    }

    mutating func invalidate() {
        if case .reading(let current) = activity {
            activity = .cancelling(current)
        }
        outcome = nil
    }
}
