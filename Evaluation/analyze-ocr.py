"""Compare structured OCR with Phase 4 and audit it without changing candidate selection."""
import argparse
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import re
import statistics
import unicodedata


WORD = re.compile(r"[^\W_]+")
PUNCTUATION = re.compile(r"[,.;:!?()\[\]%-]")
TURKISH = str.maketrans("Iİçğıöşü", "ıicgiosu")


def canonical(text):
    return unicodedata.normalize("NFC", text).translate(TURKISH).lower().translate(TURKISH)


def tokens(text):
    return [m.group() for m in WORD.finditer(text)]


def align(line, reference, positions):
    """Require a unique same-length reference window with a three-token anchor."""
    n = len(line)
    if n < 4 or n > len(reference):
        return None
    starts = set()
    for i in range(n - 2):
        starts.update(j - i for j in positions.get(tuple(line[i:i + 3]), ()) if 0 <= j - i <= len(reference) - n)
    ranked = sorted(
        ((sum(a == b for a, b in zip(line, reference[j:j + n])), j) for j in starts), reverse=True
    )
    if not ranked or ranked[0][0] / n < 0.75 or (len(ranked) > 1 and ranked[0][0] == ranked[1][0]):
        return None
    return ranked[0][1]


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        new = [i]
        for j, y in enumerate(b, 1):
            new.append(min(row[j] + 1, new[-1] + 1, row[j - 1] + (x != y)))
        row = new
    return row[-1]


def distribution(values):
    if not values:
        return {"count": 0}
    values = sorted(values)
    return {"count": len(values), "min": values[0], "median": statistics.median(values),
            "p90": values[(9 * len(values) - 1) // 10], "max": values[-1]}


def overlap(a, b):
    x = max(0, min(a["x"] + a["width"], b["x"] + b["width"]) - max(a["x"], b["x"]))
    y = max(0, min(a["y"] + a["height"], b["y"] + b["height"]) - max(a["y"], b["y"]))
    return x, y


def intersection_over_union(a, b):
    x, y = overlap(a, b)
    union = a["width"] * a["height"] + b["width"] * b["height"] - x * y
    return x * y / union if union > 0 else 0


def audit(baseline, current, legacy=None):
    key = lambda r: (r["image"], r["mode"])
    old = {key(r): r for r in baseline["runs"]}
    new = {key(r): r for r in current["runs"]}
    timing_control = {key(r): r for r in legacy["runs"]} if legacy else {}
    assert len(new) == len(old) == 90 and new.keys() == old.keys()
    assert not legacy or new.keys() == timing_control.keys()
    fields = ("rawOCR", "normalizedOCR", "detections", "comparison", "expected", "imageMetadata", "status")
    parity = {field: [] for field in fields}
    legacy_differences = {field: [] for field in ("rawOCR", "normalizedOCR", "detections")} if legacy else None
    exact_lines = defaultdict(list)
    confidence = defaultdict(list)
    counts = Counter()
    rescues, punctuation, inversions, outside_boxes = [], [], [], []
    timings = defaultdict(lambda: defaultdict(list))
    for k, run in new.items():
        for field in fields:
            if run[field] != old[k][field]:
                parity[field].append(k)
        assert run["status"] == "completed", k
        if legacy_differences is not None:
            for field in legacy_differences:
                if run[field] != timing_control[k][field]:
                    legacy_differences[field].append(k)
        raw = run["structuredOCR"]
        assert raw["mode"] == run["mode"]
        assert raw["image"]["pixelWidth"] == run["imageMetadata"]["width"]
        assert raw["image"]["pixelHeight"] == run["imageMetadata"]["height"]
        assert raw["image"]["orientationEXIF"] == [1, 3, 8, 6, 2, 4, 5, 7][run["imageMetadata"]["uiImageOrientation"]]
        observations = raw["observations"]
        assert [o["index"] for o in observations] == list(range(len(observations)))
        assert "\n".join(o["primary"]["text"] for o in observations if o.get("primary") is not None) == run["rawOCR"]
        for field in ("visionDurationSeconds", "totalDurationSeconds"):
            assert raw[field] >= 0
            timings[run["mode"]]["structured/" + field].append(raw[field])
            if legacy:
                older = timing_control[k]["legacyTiming"][field]
                assert older >= 0
                timings[run["mode"]]["legacyReplay/" + field].append(older)
                timings[run["mode"]]["delta/" + field].append(raw[field] - older)
        reference = canonical(run["annotation"]["Text"])
        ref_matches = list(WORD.finditer(reference))
        ref_words = [m.group() for m in ref_matches]
        positions = defaultdict(list)
        for i in range(len(ref_words) - 2):
            positions[tuple(ref_words[i:i + 3])].append(i)
        prior = None
        for obs in observations:
            counts["observations"] += 1
            box = obs["box"]
            assert box["width"] >= 0 and box["height"] >= 0 and all(math.isfinite(v) for v in box.values())
            if (min(box["x"], box["y"]) < 0 or box["x"] + box["width"] > 1
                    or box["y"] + box["height"] > 1):
                outside_boxes.append({"image": k[0], "mode": k[1], "index": obs["index"], "box": box})
            candidates = obs["alternatives"]
            assert len(candidates) <= 3
            counts[f"observationsWith{len(candidates)}Alternatives"] += 1
            assert all(0 <= c["confidence"] <= 1 for c in candidates)
            primary = obs.get("primary")
            if primary is None:
                counts["missingPrimary"] += 1
                continue
            assert 0 <= primary["confidence"] <= 1
            if prior:
                previous = prior["box"]
                x, y = overlap(previous, box)
                if (x >= 0.5 * min(previous["width"], box["width"]) and y == 0
                        and box["y"] >= previous["y"] + previous["height"] + 0.005):
                    inversions.append({"image": k[0], "mode": k[1], "previous": prior, "next": obs})
            prior = obs
            line = canonical(primary["text"])
            line_matches = list(WORD.finditer(line))
            words = [m.group() for m in line_matches]
            start = align(words, ref_words, positions)
            if start is None:
                counts["noUniqueReferenceWindow"] += 1
                continue
            target = ref_words[start:start + len(words)]
            ref_span = reference[ref_matches[start].start():ref_matches[start + len(words) - 1].end()]
            location = {"image": k[0], "mode": k[1], "index": obs["index"], "box": box}
            label = "referenceExactWords" if words == target else "referenceDifferentWords"
            confidence[label].append(primary["confidence"])
            confidence[k[1] + "/" + label].append(primary["confidence"])
            if words == target:
                exact_lines[k].append((obs, words))
            else:
                ref_text = " ".join(target)
                initial = distance(" ".join(words), ref_text)
                options = []
                for i, candidate in enumerate(candidates, 2):
                    alternative = tokens(canonical(candidate["text"]))
                    edits = distance(" ".join(alternative), ref_text)
                    if edits < initial:
                        # Count a confirmed word repair only at the same aligned token index.
                        repairs = [j for j, (p, q, t) in enumerate(zip(words, alternative, target))
                                   if p != t and q == t] if len(alternative) == len(target) else []
                        options.append((edits, i, candidate, repairs))
                if options:
                    edits, rank, candidate, repairs = min(options, key=lambda o: (o[0], o[1]))
                    rescues.append({**location, "primary": primary, "candidate": candidate, "rank": rank,
                                    "referenceWindow": ref_span, "primaryEdits": initial,
                                    "candidateEdits": edits, "repairedWordIndices": repairs})
            for i in range(len(words) - 1):
                if words[i:i + 2] != target[i:i + 2]:
                    continue
                expected = reference[ref_matches[start + i].end():ref_matches[start + i + 1].start()]
                observed = line[line_matches[i].end():line_matches[i + 1].start()]
                lost = Counter(PUNCTUATION.findall(expected)) - Counter(PUNCTUATION.findall(observed))
                added = Counter(PUNCTUATION.findall(observed)) - Counter(PUNCTUATION.findall(expected))
                if lost or added:
                    punctuation.append({**location, "adjacentWords": words[i:i + 2], "ocrBetween": observed,
                                        "referenceBetween": expected, "lost": dict(lost), "added": dict(added)})

    region_differences = []
    for (image, mode), lines in exact_lines.items():
        for obs, words in lines:
            for other in ("original", "grayscale", "enhanced"):
                if other == mode:
                    continue
                run = new[(image, other)]
                if re.search(r"(?<!\w)" + re.escape(" ".join(words)) + r"(?!\w)",
                             " ".join(tokens(canonical(run["rawOCR"])))):
                    continue
                nearby = [candidate for candidate in run["structuredOCR"]["observations"]
                          if intersection_over_union(obs["box"], candidate["box"]) >= 0.20]
                region_differences.append({"image": image, "readableMode": mode, "comparisonMode": other,
                                           "referenceSupportedLine": obs, "overlappingObservations": nearby})
    return {"structuredRunID": current["runID"], "phase4RunID": baseline["runID"],
            "legacyReplayRunID": legacy["runID"] if legacy else None,
            "parityDifferences": parity, "legacyReplayDifferences": legacy_differences,
            "baselineMetrics": baseline["metrics"]["total"], "structuredMetrics": current["metrics"]["total"],
            "observations": dict(counts),
            "confidence": {k: {**distribution(v), "histogram": dict(sorted(Counter(v).items()))}
                           for k, v in confidence.items()},
            "timingsSeconds": {mode: {k: distribution(v) for k, v in values.items()} for mode, values in timings.items()},
            "legacyTimingControl": [{"image": r["image"], "mode": r["mode"], **r["legacyTiming"]}
                                    for r in timing_control.values()],
            "alternativeRecovery": rescues, "punctuationDifferences": punctuation,
            "readingOrderSignals": inversions, "crossModeRegionDifferences": region_differences,
            "boxesOutsideUnitBounds": outside_boxes}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("phase4", type=Path)
    cli.add_argument("structured", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--legacy-timing", type=Path)
    args = cli.parse_args()
    legacy = json.loads(args.legacy_timing.read_text()) if args.legacy_timing else None
    report = audit(json.loads(args.phase4.read_text()), json.loads(args.structured.read_text()), legacy)
    with args.output.open("x") as stream:
        json.dump(report, stream, ensure_ascii=False, indent=2)
        stream.write("\n")
