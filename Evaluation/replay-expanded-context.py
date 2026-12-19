#!/usr/bin/env python3
"""Replay frozen, normalized development OCR through the current detector."""
import csv
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
baseline = root / "Evaluation/expanded-baseline-v1-2026-12-17.json"
manifest = Path.home() / "Desktop/dataset_v2/development_manifest.csv"
payload = json.loads(baseline.read_text())
with manifest.open(newline="", encoding="utf-8-sig") as stream:
    rows = list(csv.DictReader(stream, delimiter=";"))
names = {row["Image"] for row in rows if row["Split"] == "development"}
runs = payload["runs"]
if (hashlib.sha256(manifest.read_bytes()).hexdigest() != payload["configuration"]["manifestSHA256"]
        or len(names) != 87 or len(runs) != 261
        or {(r["image"], r["mode"]) for r in runs} != {
            (name, mode) for name in names for mode in ("original", "grayscale", "enhanced")
        } or any(r["status"] != "completed" for r in runs)):
    raise ValueError("Frozen development replay input mismatch")

runner = (root / "Evaluation/SimulatorRunner.swift").read_text()
encoder = runner[runner.index("    private func encodeDetections("):runner.rindex("}")]

source = """import Foundation

@main
struct ExpandedContextReplay {
    static func main() throws {
        let source = try Data(contentsOf: URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json"))
        let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: source)
        try AllergenStore.validate(catalog)
        let store = AllergenStore(catalog: catalog)
        let detector = try AllergenDetector(catalog: catalog)
        let texts = try JSONDecoder().decode([String].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let clock = ContinuousClock()
        let results = texts.map { text in
            let start = clock.now
            let evidence = detector.detect(in: text)
            let parts = start.duration(to: clock.now).components
            return ["detections": Self().encodeDetections(evidence, store: store),
                    "detectorSeconds": Double(parts.seconds) + Double(parts.attoseconds) / 1e18] as [String: Any]
        }
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: results))
    }
""" + encoder + "}"

with tempfile.TemporaryDirectory(prefix="context-replay-") as scratch:
    folder = Path(scratch)
    script = folder / "Replay.swift"
    binary = folder / "replay"
    script.write_text(source)
    detector_source = root / "AlerjenTespitSistemi/Services/AllergenDetector.swift"
    subprocess.run(["swiftc", "-module-cache-path", str(folder / "cache"),
                    "AlerjenTespitSistemi/Models/Allergen.swift",
                    "AlerjenTespitSistemi/Models/AllergenDetection.swift",
                    "AlerjenTespitSistemi/Services/AllergenStore.swift", str(detector_source),
                    str(script), "-o", str(binary)], cwd=root, check=True)
    result = subprocess.check_output([str(binary)], cwd=root,
                                     input=json.dumps([r["normalizedOCR"] for r in runs]).encode())

detected = json.loads(result)
output = {"configuration": dict(payload["configuration"], capture="frozenOCRReplay"),
          "environment": dict(payload["environment"], detectorExecution="macOS native replay"),
          "runs": []}
output["configuration"]["sourceSHA256"] = dict(output["configuration"]["sourceSHA256"])
output["configuration"]["sourceSHA256"][str(detector_source.relative_to(root))] = hashlib.sha256(detector_source.read_bytes()).hexdigest()
for run, revised in zip(runs, detected, strict=True):
    keys = ("image", "mode", "modeName", "imageMetadata", "status", "rawOCR", "normalizedOCR")
    output["runs"].append({**{key:run[key] for key in keys}, **revised})
with Path(sys.argv[1]).open("x", encoding="utf-8") as stream:
    json.dump(output, stream, ensure_ascii=False)
