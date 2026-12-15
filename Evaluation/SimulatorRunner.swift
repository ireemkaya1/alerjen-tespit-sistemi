import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers
import CryptoKit

@main
struct SimulatorRunner: App {
    @State private var status = "Running OCR baseline"

    var body: some Scene {
        WindowGroup {
            Text(status).task {
                do {
                    try await run()
                    status = "OCR baseline finished"
                } catch {
                    status = String(describing: error)
                    print(status)
                }
            }
        }
    }

    private func run() async throws {
        let arguments = Array(CommandLine.arguments.dropFirst())
        guard let token = arguments.first else { return }
        let output = URL.documentsDirectory.appendingPathComponent("baseline-\(token).json")
        let store = try AllergenStore.load()
        let detector = try AllergenDetector(catalog: store.catalog)
        var runs: [[String: Any]] = []
        for name in arguments.dropFirst() {
            let url = Bundle.main.bundleURL.appendingPathComponent(name)
            let data = try? Data(contentsOf: url)
            let image = data.flatMap { UIImage(data: $0) }
            let type = data.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
                .flatMap { CGImageSourceGetType($0) }.map { $0 as String }
            for mode in ImageMode.allCases {
                var row: [String: Any] = ["image": name, "mode": mode.rawValue, "modeName": mode.title]
                if let data, let image, let cgImage = image.cgImage {
                    row["imageMetadata"] = [
                        "type": type ?? "unknown", "width": cgImage.width, "height": cgImage.height,
                        "uiImageOrientation": image.imageOrientation.rawValue,
                        "sha256": SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                    ]
                    do {
                        let result = try await OCR.recognizeDetailed(image, mode: mode)
                        let raw = result.text
                        row["structuredOCR"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(result))
                        let normalized = TextPrep.normalize(raw)
                        row["status"] = raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "emptyOCR" : "completed"
                        row["rawOCR"] = raw
                        row["normalizedOCR"] = normalized
                        row["detections"] = detector.detect(in: normalized).map { group in
                            let members = store.allergens.first { $0.id == group.groupID }?.members ?? []
                            return [
                                "groupID": group.groupID as Any? ?? NSNull(), "groupName": group.name,
                                "summary": group.summary, "primaryClassification": group.primaryClassification.rawValue,
                                "conflictingEvidence": group.hasConflictingEvidence,
                                "evidence": group.evidence.map { item -> [String: Any] in
                                    let member = members.first { $0.id == item.memberID }
                                    let kind: String
                                    let distance: Int
                                    switch item.matchKind {
                                    case .exact: kind = "exact"; distance = 0
                                    case .wordBoundary: kind = "wordBoundary"; distance = 0
                                    case .fuzzy(let edits): kind = "fuzzy"; distance = edits
                                    }
                                    return [
                                        "memberID": item.memberID as Any? ?? NSNull(), "memberName": member?.name as Any? ?? NSNull(),
                                        "term": item.term, "ocrMatch": item.matchedText, "matchKind": kind, "distance": distance,
                                        "classification": item.classification.rawValue,
                                        "contextClassification": item.contextClassification?.rawValue as Any? ?? NSNull(),
                                        "context": item.context, "reason": item.reason,
                                        "strength": String(describing: item.strength),
                                        "sulfiteThreshold": item.sulfiteThreshold.map { String(describing: $0) } as Any? ?? NSNull(),
                                        "utf16Location": item.range.location, "utf16Length": item.range.length
                                    ]
                                }
                            ] as [String: Any]
                        }
                    } catch {
                        row["status"] = "failed"
                        row["error"] = String(describing: error)
                    }
                } else {
                    row["status"] = "failed"
                    row["error"] = "The JPEG could not be decoded."
                }
                runs.append(row)
            }
        }
        let environment = ProcessInfo.processInfo.environment
        let payload: [String: Any] = [
            "runID": token, "recordedAt": ISO8601DateFormatter().string(from: Date()),
            "environment": [
                "device": environment["SIMULATOR_DEVICE_NAME"] ?? UIDevice.current.model,
                "runtime": UIDevice.current.systemVersion,
                "visionLevel": "accurate", "visionLanguageCorrection": false,
                "preferredLanguages": ["tr-TR", "en-US"]
            ],
            "runs": runs
        ]
        try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            .write(to: output, options: .atomic)
    }
}
