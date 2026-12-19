"""Score paired Vision/geometric runs using the project's existing CSV scorer."""
import argparse
from collections import Counter
import itertools
import json
from pathlib import Path
import statistics
import subprocess
import tempfile
import unicodedata

SCORES = {"contains", "mayContain", "negativeClaim"}
HERE = Path(__file__).resolve().parent


def load(path):
    return json.loads(Path(path).read_text())


def write(path, data):
    with Path(path).open("x") as stream:
        json.dump(data, stream, ensure_ascii=False, indent=2)
        stream.write("\n")


def score(capture, labels, replay, temp, name):
    raw, compared, output = (temp / f"{name}-{x}.json" for x in ("raw", "compared", "scored"))
    write(raw, capture)
    subprocess.run(["ruby", HERE / "compare.rb", raw, labels, compared], check=True)
    subprocess.run(["ruby", HERE / "analyze-full.rb", compared, replay, output], check=True)
    return load(output)


def sequence_metrics(rows, layout):
    line_position = {obs: (block, line, column)
                     for block, lines in enumerate(layout)
                     for line, indices in enumerate(lines)
                     for column, obs in enumerate(indices)}
    checks = Counter()
    for lines in rows.values():
        for line in lines:
            for a, b in zip(line, line[1:]):
                checks["sameRowPairs"] += 1
                checks["joinedSameRow"] += line_position[a][:2] == line_position[b][:2]
                checks["correctWithinRowOrder"] += line_position[a] < line_position[b]
        for a, b in zip(lines, lines[1:]):
            if a and b:
                checks["adjacentPrintedRowPairs"] += 1
                checks["correctRowOrder"] += max(line_position[i] for i in a) < min(line_position[i] for i in b)
                checks["separatePrintedRows"] += line_position[a[-1]][:2] != line_position[b[0]][:2]
                checks["sameOutputBlockForAdjacentRows"] += line_position[a[-1]][0] == line_position[b[0]][0]
    for left, right in itertools.combinations(rows.values(), 2):
        for a in itertools.chain.from_iterable(left):
            for b in itertools.chain.from_iterable(right):
                checks["crossReferenceBlockObservationPairs"] += 1
                checks["sameOutputRowAcrossReferenceBlocks"] += line_position[a][:2] == line_position[b][:2]
                checks["sameOutputBlockAcrossReferenceBlocks"] += line_position[a][0] == line_position[b][0]
    return dict(checks)


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        nxt = [i]
        for j, y in enumerate(b, 1):
            nxt.append(min(row[j] + 1, nxt[-1] + 1, row[j - 1] + (x != y)))
        row = nxt
    return row[-1]


def canonical(text):
    return " ".join(unicodedata.normalize("NFC", text).translate(str.maketrans("Iİ", "ıi")).lower().split())


def evaluate_reference(run, layout, references):
    image = references["images"].get(run["image"])
    if not image or not (rows := image["blocksByMode"].get(run["mode"])):
        return None
    strings = {o["index"]: o["primary"]["text"] for o in run["structuredOCR"]["observations"] if o.get("primary")}
    # Vision's text projection emits one line per observation and no explicit blocks.
    baseline = [[[i] for i in strings]]
    result = {"vision": sequence_metrics(rows, baseline), "geometric": sequence_metrics(rows, layout),
              "visuallyConfirmedRowsWithNoMappedOCR": sum(not line for ls in rows.values() for line in ls)}
    for name, reference in image.get("transcriptions", {}).items():
        ids = {i for line in rows[name] for i in line}
        expected = canonical(reference)
        result.setdefault("partialCER-WER", {})[name] = {}
        for method, output in (("vision", baseline), ("geometric", layout)):
            observed = canonical(" ".join(strings[i] for block in output for line in block for i in line if i in ids))
            result["partialCER-WER"][name][method] = {
                "referenceCharacters": len(expected), "referenceWords": len(expected.split()),
                "characterEdits": distance(observed, expected), "wordEdits": distance(observed.split(), expected.split())
            }
    return result


def evidence(run):
    return Counter((group["groupID"], item["memberID"], item["classification"], item["term"],
                    " ".join(item["ocrMatch"].split()))
                   for group in run["detections"] for item in group["evidence"] if item["classification"] in SCORES)


def statuses(run):
    return {(e.get("groupID"), e.get("memberID"), e["classification"], e["label"]): e["status"]
            for e in run["comparison"]["expectedResults"] if e["status"] != "unscorable"}


def summary(values):
    ordered = sorted(values)
    return {"median": statistics.median(values), "p90": ordered[(len(values) * 9 - 1) // 10]}


def compare(capture, historical, labels, replay, references):
    # Run the same evaluator on both branches and retain the original observations only once.
    experiment = {"runID": capture["runID"], "environment": capture["environment"], "recordedAt": capture["recordedAt"],
                  "runs": []}
    for run in capture["runs"]:
        paired = run["readingOrderExperiment"]
        experiment["runs"].append({**{k: run[k] for k in ("image", "mode", "modeName", "imageMetadata", "status")},
                                   "rawOCR": paired["layout"]["text"], "normalizedOCR": paired["normalizedOCR"],
                                   "detections": paired["detections"]})
    with tempfile.TemporaryDirectory() as directory:
        temp = Path(directory)
        original = score(capture, labels, replay, temp, "vision")
        geometric = score(experiment, labels, replay, temp, "geometric")

    lookup = lambda run: (run["image"], run["mode"])
    before = {lookup(r): r for r in historical["runs"]}
    after = {lookup(r): r for r in geometric["runs"]}
    assert len(before) == len(after) == len(original["runs"]) == 90
    assert before.keys() == after.keys() == {lookup(r) for r in original["runs"]}
    details = []
    timings = []
    aggregate = Counter()
    for run in original["runs"]:
        k = lookup(run)
        baseline = before[k]
        alternative = after[k]
        assert run["status"] == "completed"
        parity = [field for field in ("rawOCR", "normalizedOCR", "detections", "comparison", "imageMetadata")
                  if run[field] != baseline[field]]
        paired = run["readingOrderExperiment"]
        layout = paired["layout"]["blocks"]
        observations = {o["index"]: o["primary"]["text"] for o in run["structuredOCR"]["observations"] if o.get("primary")}
        ids = [i for b in layout for line in b for i in line]
        assert sorted(ids) == sorted(observations), k
        without_space = lambda s: "".join(s.split())
        assert without_space(paired["layout"]["text"]) == without_space("".join(observations[i] for i in ids)), k
        old_status, new_status = statuses(run), statuses(alternative)
        assert old_status.keys() == new_status.keys()
        transitions = [{"group": g, "member": m, "class": c, "label": label, "vision": value,
                        "geometric": new_status[g, m, c, label]}
                       for (g, m, c, label), value in old_status.items() if new_status[g, m, c, label] != value]
        removed = evidence(run) - evidence(alternative)
        added = evidence(alternative) - evidence(run)
        aggregate.update({"observations": len(ids), "blocks": len(layout), "rows": sum(map(len, layout)),
                          "mergedRows": sum(len(line) > 1 for b in layout for line in b),
                          "fallbackObservations": len(paired["layout"]["fallbackIndices"]),
                          "changedOrderRuns": ids != list(observations),
                          "changedTextRuns": run["rawOCR"] != alternative["rawOCR"],
                          "changedNormalizedRuns": run["normalizedOCR"] != alternative["normalizedOCR"],
                          "lostEvidence": removed.total(), "newEvidence": added.total(),
                          "gainedCorrectContexts": sum(x["geometric"] == "matched" for x in transitions),
                          "lostCorrectContexts": sum(x["vision"] == "matched" for x in transitions)})
        timings.append({f: paired[f] for f in ("layoutSeconds", "geometricNormalizeAndDetectSeconds",
                                               "visionNormalizeAndDetectSeconds")})
        paired["comparison"] = alternative["comparison"]
        details.append({"image": k[0], "mode": k[1], "historicalDifferences": parity,
                        "contextChanges": transitions,
                        "lostEvidence": [(*item, count) for item, count in removed.items()],
                        "newEvidence": [(*item, count) for item, count in added.items()],
                        "visualReferenceChecks": evaluate_reference(run, layout, references)})
    original["geometricMetrics"] = geometric["metrics"]
    original["readingOrderComparison"] = {"totals": dict(aggregate), "runs": details,
                                          "timingsSeconds": {f: summary([t[f] for t in timings]) for f in timings[0]}}
    return original


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("capture", "historical", "labels", "replay", "reference", "output"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    write(args.output, compare(load(args.capture), load(args.historical), args.labels.resolve(),
                               args.replay.resolve(), load(args.reference)))
