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
        let option = arguments.dropFirst().first ?? ""
        let compareReadingOrder = option == "--reading-order"
        let regionalPilot = option == "--regional-pilot"
        let compareRegions = regionalPilot || option == "--regional-auto"
        let imageNames = arguments.dropFirst(compareReadingOrder || compareRegions ? 2 : 1)
        let references = regionalPilot ? try loadRegionalReferences() : []
        let encoder = JSONEncoder()
        for name in imageNames {
            let url = Bundle.main.bundleURL.appendingPathComponent(name)
            let data = try? Data(contentsOf: url)
            let image = data.flatMap { UIImage(data: $0) }
            let type = data.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
                .flatMap { CGImageSourceGetType($0) }.map { $0 as String }
            let firstRun = runs.count
            var fullResults: [ImageMode: OCRResult] = [:]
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
                        if compareRegions { fullResults[mode] = result }
                        let raw = result.text
                        row["structuredOCR"] = try JSONSerialization.jsonObject(with: encoder.encode(result))
                        let clock = ContinuousClock()
                        let baselineStart = clock.now
                        let normalized = TextPrep.normalize(raw)
                        row["status"] = raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "emptyOCR" : "completed"
                        row["rawOCR"] = raw
                        row["normalizedOCR"] = normalized
                        let baseline = detector.detect(in: normalized)
                        let baselineElapsed = baselineStart.duration(to: clock.now)
                        row["detections"] = encodeDetections(baseline, store: store)
                        if compareReadingOrder {
                            let layoutStart = clock.now
                            let layout = OCRReadingOrder.arrange(result)
                            let layoutElapsed = layoutStart.duration(to: clock.now)
                            let detectionStart = clock.now
                            let experimentalText = TextPrep.normalize(layout.text)
                            let experimental = detector.detect(in: experimentalText)
                            let detectionElapsed = detectionStart.duration(to: clock.now)
                            row["readingOrderExperiment"] = [
                                "layout": try JSONSerialization.jsonObject(with: encoder.encode(layout)),
                                "normalizedOCR": experimentalText,
                                "detections": encodeDetections(experimental, store: store),
                                "layoutSeconds": seconds(layoutElapsed),
                                "geometricNormalizeAndDetectSeconds": seconds(detectionElapsed),
                                "visionNormalizeAndDetectSeconds": seconds(baselineElapsed)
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
            if compareRegions, let image, fullResults.count == ImageMode.allCases.count {
                for (offset, mode) in ImageMode.allCases.enumerated() {
                    guard let full = fullResults[mode] else { continue }
                    runs[firstRun + offset]["regionalAutomatic"] = await evaluateAutomaticRegion(
                        image: image, mode: mode, full: full, peers: fullResults, detector: detector, store: store
                    )
                }
                if regionalPilot, let full = fullResults[.original] {
                    runs[firstRun]["regionalManual"] = await evaluateManualRegions(
                        image: image, geometry: full.image, references: references.filter { $0.image == name }
                    )
                }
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

    private struct RegionalReference: Decodable {
        let id: String
        let image: String
        let region: OCRRegion
        let padding: Double
    }

    private func loadRegionalReferences() throws -> [RegionalReference] {
        struct Manifest: Decodable { let regions: [RegionalReference] }
        let path = Bundle.main.bundleURL.appendingPathComponent("regional-references.json")
        return try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: path)).regions
    }

    private func evaluateManualRegions(image: UIImage, geometry: OCRResult.ImageGeometry,
                                       references: [RegionalReference]) async -> [[String: Any]] {
        var trials: [[String: Any]] = []
        let settings: [(String, Double, ImageMode)] = [
            ("crop", 1, .original), ("scaled", 1.5, .original),
            ("scaledGrayscale", 1.5, .grayscale), ("scaledEnhanced", 1.5, .enhanced)
        ]
        for reference in references {
            for (variant, scale, mode) in settings {
                var trial: [String: Any] = ["id": reference.id, "variant": variant]
                do {
                    let reading = try await RegionalOCR.read(image, geometry: geometry, region: reference.region,
                                                            padding: reference.padding, scale: scale, mode: mode)
                    trial["reading"] = try json(reading)
                } catch {
                    trial["error"] = String(describing: error)
                }
                trials.append(trial)
            }
        }
        return trials
    }

    private func evaluateAutomaticRegion(
        image: UIImage, mode: ImageMode, full: OCRResult, peers: [ImageMode: OCRResult],
        detector: AllergenDetector, store: AllergenStore
    ) async -> [String: Any] {
        let clock = ContinuousClock()
        let start = clock.now
        var record: [String: Any] = ["status": "noProposal", "extraVisionCalls": 0]
        let baseline = RegionalConsensus.lines(full)
        let support = ImageMode.allCases.filter { $0 != mode }.compactMap { peer in
            peers[peer].map { (peer.rawValue, RegionalConsensus.lines($0)) }
        }
        if let proposal = RegionalConsensus.propose(baseline: baseline, peers: support) {
            do {
                record["proposal"] = try json(proposal)
                record["extraVisionCalls"] = 1
                let reading = try await RegionalOCR.read(image, geometry: full.image, region: proposal.line.region,
                                                        padding: 16, scale: 1.5, mode: .original)
                record["reading"] = try json(reading)
                record["status"] = "noRegionalAgreement"
                if let merged = RegionalConsensus.merge(reading.lines, proposal: proposal, into: baseline) {
                    let normalized = TextPrep.normalize(merged)
                    let findings = detector.detect(in: normalized)
                    record["status"] = "evidenceGuardRejected"
                    if RegionalEvidenceGuard.preserves(detector.detect(in: TextPrep.normalize(full.text)), in: findings) {
                        record["status"] = "accepted"
                        record["rawOCR"] = merged
                        record["normalizedOCR"] = normalized
                        record["detections"] = encodeDetections(findings, store: store)
                    }
                }
            } catch {
                record["status"] = "error"
                record["error"] = String(describing: error)
            }
        }
        record["extraElapsedSeconds"] = seconds(start.duration(to: clock.now))
        return record
    }

    private func json<T: Encodable>(_ value: T) throws -> Any {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(value))
    }

    private func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    private func encodeDetections(_ results: [AllergenDetection], store: AllergenStore) -> [[String: Any]] {
        results.map { group in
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
    }
}
