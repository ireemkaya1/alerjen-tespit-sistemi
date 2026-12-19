"""Score the manual pilot and the independent automatic regional OCR branch."""
import argparse
from collections import Counter
import importlib.util
import json
import math
from pathlib import Path
import statistics
import tempfile

SCORER = Path(__file__).with_name("compare-reading-order.py")
spec = importlib.util.spec_from_file_location("reading_order_scoring", SCORER)
scorer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scorer)


def distribution(values):
    if not values:
        return None
    return {"count": len(values), "median": statistics.median(values),
            "p95": sorted(values)[math.ceil(0.95 * len(values)) - 1]}


def error_keys(reference, prediction):
    """Minimum edit alignment, with repeatable diagonal/delete/insert tie breaking."""
    matrix = [list(range(len(prediction) + 1))]
    for i, a in enumerate(reference, 1):
        row = [i]
        for j, b in enumerate(prediction, 1):
            row.append(min(matrix[-1][j - 1] + (a != b), matrix[-1][j] + 1, row[-1] + 1))
        matrix.append(row)
    i, j = len(reference), len(prediction)
    edits = Counter()
    while i or j:
        if i and j and matrix[i][j] == matrix[i - 1][j - 1] + (reference[i - 1] != prediction[j - 1]):
            if reference[i - 1] != prediction[j - 1]:
                edits[(i - 1, "substitution", prediction[j - 1])] += 1
            i, j = i - 1, j - 1
        elif i and matrix[i][j] == matrix[i - 1][j] + 1:
            edits[(i - 1, "deletion", reference[i - 1])] += 1
            i -= 1
        else:
            edits[(i, "insertion", prediction[j - 1])] += 1
            j -= 1
    return edits


def footprint(box):
    return {**box, "y": 1 - box["y"] - box["height"]}


def project(lines, roi):
    selected = []
    for line in lines:
        b = line["region"]
        x = max(0, min(b["x"] + b["width"], roi["x"] + roi["width"]) - max(b["x"], roi["x"]))
        y = max(0, min(b["y"] + b["height"], roi["y"] + roi["height"]) - max(b["y"], roi["y"]))
        if b["width"] > 0 and b["height"] > 0 and x * y >= 0.5 * b["width"] * b["height"]:
            selected.append(line["text"])
    return " ".join(selected), len(selected)


def baseline_lines(run):
    return [{"index": o["index"], "text": o["primary"]["text"], "region": footprint(o["box"])}
            for o in run["structuredOCR"]["observations"] if o.get("primary")]


def score_text(reference, prediction, previous=None):
    if reference is None:
        return None
    ref, observed = map(scorer.canonical, (reference, prediction))
    chars = error_keys(ref, observed)
    words = error_keys(ref.split(), observed.split())
    result = {"characterEdits": chars.total(), "referenceCharacters": len(ref),
              "wordEdits": words.total(), "referenceWords": len(ref.split()),
              "exactLine": ref == observed}
    if previous is not None:
        old = error_keys(ref, scorer.canonical(previous))
        result.update({"removedCharacterErrors": (old - chars).total(), "newCharacterErrors": (chars - old).total(),
                       "recoveredMissingLine": not previous and ref == observed})
    return result


def audit_pilot(capture, manifest):
    outcomes = []
    for ref in manifest["regions"]:
        r = next(r for r in capture["runs"] if r["image"] == ref["image"] and r["mode"] == "original")
        baselines = {}
        for run in capture["runs"]:
            if run["image"] != ref["image"]:
                continue
            text, count = project(baseline_lines(run), ref["region"])
            baselines[run["mode"]] = {"regionText": text, "inRegionObservations": count,
                                        "fullObservationCount": len(baseline_lines(run)),
                                        "score": score_text(ref["reference"], text)}
        previous = baselines["original"]["regionText"]
        variants = []
        for trial in r["regionalManual"]:
            if trial["id"] != ref["id"]:
                continue
            if "reading" not in trial:
                variants.append(trial)
                continue
            reading = trial["reading"]
            text, count = project(reading["lines"], ref["region"])
            variants.append({"variant": trial["variant"], "regionText": text, "inRegionObservations": count,
                             "outsideCoreObservations": len(reading["lines"]) - count,
                             "score": score_text(ref["reference"], text, previous),
                             "comparisonToGrayscaleFull": score_text(ref["reference"], text, baselines["grayscale"]["regionText"]),
                             "elapsedSeconds": reading["elapsedSeconds"]})
        outcomes.append({"reference": ref, "baselines": baselines, "variants": variants})
    return {**capture, "manualRegionAudit": outcomes}


def audit_automatic(capture, historical, labels, replay, manifest=None):
    automatic = {**capture, "runs": []}
    for run in capture["runs"]:
        data = run["regionalAutomatic"]
        automatic["runs"].append({**run, **{k: data[k] for k in ("rawOCR", "normalizedOCR", "detections") if k in data}})
    with tempfile.TemporaryDirectory() as directory:
        temp = Path(directory)
        same = scorer.score(capture, labels, replay, temp, "vision")
        changed = scorer.score(automatic, labels, replay, temp, "regional")
    key = lambda r: (r["image"], r["mode"])
    old = {key(r): r for r in historical["runs"]}
    assert len(old) == len(capture["runs"]) == len(changed["runs"]) == 90
    stats, status, time, regional_time = Counter(), Counter(), [], []
    comparisons = []
    visual_checks = []
    references = {(r["image"], r["mode"]): r for r in (manifest or {}).get("automaticVisualChecks", [])}
    for a, b in zip(same["runs"], changed["runs"], strict=True):
        k = key(a)
        assert k == key(b)
        legacy = old[k]
        assert a["status"] == b["status"] == "completed"
        stage = a["regionalAutomatic"]
        b_status = scorer.statuses(b)
        a_status = scorer.statuses(a)
        assert a_status.keys() == b_status.keys()
        transitions = [{"group": g, "member": m, "class": c, "label": l, "from": a_status[g,m,c,l], "to": s}
                       for (g,m,c,l), s in b_status.items() if a_status[g,m,c,l] != s]
        old_evidence, new_evidence = scorer.evidence(a), scorer.evidence(b)
        lost, gained = old_evidence - new_evidence, new_evidence - old_evidence
        stats.update({"extraVisionCalls": stage["extraVisionCalls"], "lostCertainEvidence": lost.total(),
                      "newCertainEvidence": gained.total(),
                      "gainedCorrectContexts": sum(d["to"] == "matched" for d in transitions),
                      "lostCorrectContexts": sum(d["from"] == "matched" for d in transitions)})
        status[stage["status"]] += 1
        elapsed = stage["extraElapsedSeconds"]
        time.append(elapsed)
        if stage["extraVisionCalls"]:
            regional_time.append(elapsed)
        if k in references and stage["status"] == "accepted":
            ref = references[k]
            proposal = stage["proposal"]
            replaced = proposal.get("replaces")
            old_line = next((line["text"] for line in baseline_lines(a)
                             if replaced is not None and line["index"] == replaced), "")
            result = next((line["text"] for line in stage["reading"]["lines"]
                           if scorer.canonical(line["text"]) == scorer.canonical(proposal["line"]["text"])), "")
            visual_checks.append({"reference": ref, "before": old_line, "after": result,
                                  "beforeScore": score_text(ref["reference"], old_line),
                                  "afterScore": score_text(ref["reference"], result, old_line)})
        stage["comparison"] = b["comparison"]
        comparisons.append({"image": k[0], "mode": k[1], "historicalDifferences": [
            f for f in ("rawOCR", "normalizedOCR", "detections", "comparison", "imageMetadata") if a[f] != legacy[f]],
            "contextChanges": transitions, "lostCertainEvidence": [(*k, n) for k, n in lost.items()],
            "newCertainEvidence": [(*k, n) for k, n in gained.items()]})
    same["automaticMetrics"] = changed["metrics"]
    same["regionalComparison"] = {"statusCounts": status, "totals": stats, "runs": comparisons,
        "automaticVisualChecks": visual_checks,
        "durationSeconds": {"automaticExtraAllRuns": distribution(time),
                            "automaticExtraWhenRequested": distribution(regional_time),
                            "fullImageOCR": distribution([r["structuredOCR"]["totalDurationSeconds"] for r in same["runs"]]),
                            "fullImagePlusAutomatic": distribution([
                                r["structuredOCR"]["totalDurationSeconds"] + r["regionalAutomatic"]["extraElapsedSeconds"]
                                for r in same["runs"]])}}
    return same


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cmd = cli.add_subparsers(dest="mode", required=True)
    p = cmd.add_parser("pilot")
    for name in ("capture", "references", "output"):
        p.add_argument(name, type=Path)
    a = cmd.add_parser("auto")
    for name in ("capture", "historical", "labels", "replay", "output"):
        a.add_argument(name, type=Path)
    a.add_argument("--reference", type=Path)
    args = cli.parse_args()
    if args.mode == "pilot":
        result = audit_pilot(scorer.load(args.capture), scorer.load(args.references))
    else:
        result = audit_automatic(scorer.load(args.capture), scorer.load(args.historical),
                                 args.labels.resolve(), args.replay.resolve(),
                                 scorer.load(args.reference) if args.reference else None)
    scorer.write(args.output, result)
