#!/usr/bin/env python3
"""Run the frozen development manifest using the production OCR path on Simulator."""
import csv
import hashlib
import json
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

root = Path(__file__).resolve().parents[1]
desktop = Path.home() / "Desktop"
if len(sys.argv) not in (2, 3):
    raise SystemExit("Usage: run-expanded-baseline.py output.json [development_manifest.csv]")
manifest = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else desktop / "dataset_v2" / "development_manifest.csv"
destination = Path(sys.argv[1]).resolve()
if destination.exists():
    raise SystemExit(f"Output exists: {destination}")

def command(*args):
    return subprocess.check_output(args, cwd=root, text=True).strip()

def read_manifest(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, delimiter=";"))

frames = read_manifest(manifest)
holdout = read_manifest(desktop / "dataset_v2" / "holdout_manifest.csv")
if len(holdout) != 24 or any(row["Split"] != "independent_test" for row in holdout):
    raise ValueError("Frozen holdout manifest has an unexpected shape")
if not frames or len({row["Image"] for row in frames}) != len(frames):
    raise ValueError("Expected unique development images")
for field in ("Image", "ImageSHA256", "ProductID"):
    if {row[field] for row in frames} & {row[field] for row in holdout}:
        raise ValueError(f"Development manifest overlaps holdout: {field}")

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

devices = json.loads(command("xcrun", "simctl", "list", "devices", "available", "-j"))["devices"]
candidates = [d for runtime, items in devices.items() if "iOS" in runtime for d in items if d["name"].startswith("iPhone")]
chosen = next((d for d in candidates if d["name"] == "iPhone 17" and d["state"] == "Booted"), None)
chosen = chosen or next((d for d in candidates if d["state"] == "Booted"), None)
chosen = chosen or next((d for d in candidates if d["name"] == "iPhone 17"), None)
if chosen is None:
    raise SystemExit("No eligible iPhone simulator")
device = chosen["udid"]
if chosen["state"] != "Booted":
    command("xcrun", "simctl", "boot", device)
command("xcrun", "simctl", "bootstatus", device, "-b")
print(f"Simulator: {chosen['name']} ({device})", flush=True)

with tempfile.TemporaryDirectory(prefix="expanded-eval-") as scratch:
    stage = Path(scratch)
    app = stage / "AllergenEvaluation.app"
    app.mkdir()
    for row in frames:
        corpus, name = row["Dataset"], row["Image"]
        if corpus not in {"dataset", "dataset_v2", "dataset_v3"} or row["Split"] != "development" or not re.fullmatch(r"IMG_\d+\.JPG", name):
            raise ValueError(row)
        image = desktop / corpus / "Images" / name
        if sha(image) != row["ImageSHA256"] or sha(desktop / corpus / "labels.csv") != row["ReferenceSHA256"]:
            raise ValueError(f"Frozen input hash mismatch: {image}")
        shutil.copyfile(image, app / name)

    catalog = root / "AlerjenTespitSistemi/Data/allergens.json"
    shutil.copyfile(catalog, app / "allergens.json")
    shutil.copyfile(root / "Evaluation/SimulatorInfo.plist", app / "Info.plist")
    runner = root / "Evaluation/SimulatorRunner.swift"
    source = runner.read_text()
    replacements = {
        "let result = try await OCR.recognizeDetailed(image, mode: mode)": "let result = try await OCR.recognizeDetailed(image, mode: mode, includeAlternatives: false)",
        "row[\"detections\"] = encodeDetections(baseline, store: store)": """row["detections"] = encodeDetections(baseline, store: store)
                        row["normalizeDetectSeconds"] = seconds(baselineElapsed)
                        row["pipelineSeconds"] = result.totalDurationSeconds + seconds(baselineElapsed)""",
    }
    for old, new in replacements.items():
        if source.count(old) != 1:
            raise ValueError(f"Runner instrumentation anchor moved: {old}")
        source = source.replace(old, new)
    instrumented = stage / runner.name
    instrumented.write_text(source)
    sources = [
        *(root / f"AlerjenTespitSistemi/Models/{name}.swift" for name in ["Allergen", "AllergenDetection", "OCRResult"]),
        *(root / f"AlerjenTespitSistemi/Services/{name}.swift" for name in ["ImagePrep", "OCR", "TextPrep", "AllergenStore", "AllergenDetector"]),
        *(root / f"Evaluation/{name}.swift" for name in ["OCRReadingOrder", "OCRRegion", "RegionalOCR", "RegionalEvidenceGuard"]),
        instrumented,
    ]
    sdk = command("xcrun", "--sdk", "iphonesimulator", "--show-sdk-path")
    command("xcrun", "--sdk", "iphonesimulator", "swiftc", "-target", f"{platform.machine()}-apple-ios26.4-simulator",
            "-sdk", sdk, "-module-cache-path", str(stage / "cache"), "-swift-version", "5",
            "-default-isolation", "MainActor", "-enable-upcoming-feature", "MemberImportVisibility", "-D", "DEBUG",
            *map(str, sources), "-o", str(app / "AllergenEvaluation"))
    bundle = "com.iremkaya.AllergenEvaluation"
    command("xcrun", "simctl", "install", device, str(app))
    container = Path(command("xcrun", "simctl", "get_app_container", device, bundle, "data"))
    token = str(uuid.uuid4())
    result = container / "Documents" / f"baseline-{token}.json"
    print(command("xcrun", "simctl", "launch", "--terminate-running-process", device, bundle, token,
                  *(row["Image"] for row in frames)), flush=True)
    deadline = time.monotonic() + 1200
    while not result.exists():
        if time.monotonic() >= deadline:
            raise TimeoutError(f"No complete result for {token}")
        time.sleep(1)
    payload = json.loads(result.read_text())
    expected = {(r["Image"], mode) for r in frames for mode in ("original", "grayscale", "enhanced")}
    actual = {(r["image"], r["mode"]) for r in payload["runs"]}
    if actual != expected or len(payload["runs"]) != len(expected):
        raise ValueError("Incomplete or unexpected run")
    payload["configuration"] = {
        "commit": command("git", "rev-parse", "HEAD"),
        "xcode": command("xcodebuild", "-version"),
        "simulatorSDK": command("xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"),
        "manifestSHA256": sha(manifest),
        "sourceSHA256": {str(p.relative_to(root)): sha(p) for p in [catalog, runner, *sources[:-1]]},
        "instrumentedRunnerSHA256": sha(instrumented),
        "includeAlternatives": False,
        "readingOrder": "Vision",
        "regionalRecovery": False,
    }
    with destination.open("x", encoding="utf-8") as stream:
        json.dump(payload, stream, ensure_ascii=False)
    print(destination, flush=True)
