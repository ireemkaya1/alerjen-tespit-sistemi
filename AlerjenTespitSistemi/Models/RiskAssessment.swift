import Foundation

enum RiskAssessmentInputState: Equatable, Sendable {
    case ocrNotPerformed
    case ocrFailed
    case emptyOCR
    case detectionFailed
    case ready

    init(recognizedText: String, detectionFailed: Bool = false) {
        if recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self = .emptyOCR
        } else {
            self = detectionFailed ? .detectionFailed : .ready
        }
    }
}

enum RiskAssessmentProfileState: Equatable, Sendable {
    case notCreated
    case empty
    case configured
}

/// Describes available label evidence, without a product safety verdict.
enum RiskAssessmentStatus: Equatable, Sendable {
    case contains
    case mayContain
    case unresolved
    case negativeClaim
    case conflicting
    case notDetected
    case unavailable
}

struct AllergenRiskAssessment: Identifiable, Sendable {
    let groupID: String
    let status: RiskAssessmentStatus
    let detections: [AllergenDetection]
    let mlSuggestion: ContextMLSuggestion?

    var id: String { groupID }
}

struct RiskAssessment: Sendable {
    let profileState: RiskAssessmentProfileState
    let inputState: RiskAssessmentInputState
    let selectedGroups: [AllergenRiskAssessment]
    // Whole-scan results, including unselected and unidentified detections.
    let detections: [AllergenDetection]
    let mlSuggestions: [String: ContextMLSuggestion]
}
