import Foundation
import CoreML

struct ContextMLSuggestion: Sendable {
    let classification: AllergenClassification
    let confidence: Double
}

final class ContextMLService {

    private struct Configuration: Decodable {
        let classes: [String]
        let vocabulary: [String: Int]
        let idf: [Double]
        let threshold: Double
    }

    private let config: Configuration
    private let model: MLModel

    init(configURL: URL, modelURL: URL) throws {

        let decoded = try JSONDecoder().decode(
            Configuration.self,
            from: Data(contentsOf: configURL)
        )

        guard
            decoded.classes == ["contains", "mayContain"],
            decoded.vocabulary.count == decoded.idf.count,
            Set(decoded.vocabulary.values) ==
                Set(0..<decoded.idf.count),
            decoded.idf.allSatisfy({
                $0.isFinite && $0 > 0
            }),
            decoded.threshold == 0.75
        else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let policy = MLModelConfiguration()
        policy.computeUnits = .cpuOnly

        self.config = decoded
        self.model = try MLModel(
            contentsOf: modelURL,
            configuration: policy
        )
    }

    static func bundled() throws -> ContextMLService {

        guard let configURL = Bundle.main.url(
            forResource: "context_ml_config",
            withExtension: "json"
        ) ?? Bundle.main.url(
            forResource: "context_ml_config",
            withExtension: "json",
            subdirectory: "Data"
        ),
        let modelURL = Bundle.main.url(
            forResource: "AllergenContextClassifier",
            withExtension: "mlmodelc"
        ) ?? Bundle.main.url(
            forResource: "AllergenContextClassifier",
            withExtension: "mlmodelc",
            subdirectory: "Data"
        ) else {
            throw CocoaError(.fileNoSuchFile)
        }

        return try ContextMLService(
            configURL: configURL,
            modelURL: modelURL
        )
    }

    private func vectorize(
        _ text: String
    ) throws -> MLMultiArray? {

        let normalized = text.lowercased()
            .replacingOccurrences(
                of: "\\s\\s+",
                with: " ",
                options: .regularExpression
            )

        let chars = Array(normalized.unicodeScalars)
        var counts: [Int: Double] = [:]

        for n in 3...5 {

            guard chars.count >= n else {
                continue
            }

            for i in 0...(chars.count - n) {

                let gram = chars[i..<(i + n)]
                    .map { String($0) }
                    .joined()

                if let index = config.vocabulary[gram] {
                    counts[index, default: 0] += 1
                }
            }
        }

        guard !counts.isEmpty else {
            return nil
        }

        let vector = try MLMultiArray(
            shape: [NSNumber(value: config.idf.count)],
            dataType: .double
        )

        for i in 0..<config.idf.count {
            vector[i] = 0
        }

        var weighted: [Int: Double] = [:]
        var squaredSum = 0.0

        for (index, count) in counts {
            let value = count * config.idf[index]
            weighted[index] = value
            squaredSum += value * value
        }

        let norm = sqrt(squaredSum)

        guard norm.isFinite && norm > 0 else {
            return nil
        }

        for (index, value) in weighted {
            vector[index] = NSNumber(
                value: value / norm
            )
        }

        return vector
    }

    func suggestion(
        for detection: AllergenDetection
    ) throws -> ContextMLSuggestion? {

        guard
            let groupID = detection.groupID,
            groupID != "sulfur-dioxide-sulfites",
            detection.primaryClassification == .unresolved,
            !detection.hasConflictingEvidence,
            !detection.evidence.isEmpty,
            Set(detection.evidence.map(\.memberID)).count <= 1,
            detection.evidence.allSatisfy({
                $0.classification == .unresolved
                && ($0.contextClassification == nil
                    || $0.contextClassification == .unresolved)
                && $0.matchKind.isDeterministic
                && $0.sulfiteThreshold == nil
            })
        else {
            return nil
        }

        var seen = Set<String>()

        let contexts = detection.evidence
            .map(\.context)
            .filter {
                !$0.isEmpty && seen.insert($0).inserted
            }

        guard let vector = try vectorize(
            contexts.joined(separator: "\n")
        ) else {
            return nil
        }

        let input = try MLDictionaryFeatureProvider(
            dictionary: [
                "tfidf": MLFeatureValue(
                    multiArray: vector
                )
            ]
        )

        let output = try model.prediction(from: input)

        guard let values = output.featureValue(
            for: "probabilityMayContain"
        )?.multiArrayValue,
        values.count == 1 else {
            return nil
        }

        let p = values[0].doubleValue

        guard p.isFinite && p >= 0 && p <= 1 else {
            return nil
        }

        let confidence = max(p, 1 - p)

        guard confidence >= config.threshold else {
            return nil
        }

        return ContextMLSuggestion(
            classification: p > 0.5
                ? .mayContain
                : .contains,
            confidence: confidence
        )
    }
}
