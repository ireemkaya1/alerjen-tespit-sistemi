#!/usr/bin/env python3
"""Score only frozen development data, separating unsupported from adjudicated predictions."""
import argparse
import csv
import hashlib
import json
import math
import re
import statistics
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

root = Path(__file__).resolve().parents[1]
desktop = Path.home() / "Desktop"
new = desktop / "dataset_v2"
out = root / "Evaluation"
claims = ("contains", "mayContain", "negativeClaim")
sulfite = "sulfur-dioxide-sulfites"
latest = out / "ocr-v2-phase3-2026-12-15.json"
catalog_path = root / "AlerjenTespitSistemi/Data/allergens.json"

def read_csv(path, delimiter=";"):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, delimiter=delimiter))

def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))

def norm(value):
    value = unicodedata.normalize("NFC", value).replace("İ", "i").replace("I", "ı").lower()
    return value.translate(str.maketrans("çğıöşü", "cgiosu"))

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def key(item):
    return item.get("groupID"), item.get("memberID"), item["classification"]

def identity_match(left, right):
    return left[0] == right[0] and (left[1] is None or left[1] == right[1])

def atoms(evidence, targets):
    result = set()
    for group, member, classification in map(key, evidence):
        if group is None:
            continue
        references = [t for t in targets if t[0] == group]
        if not (member is not None and any(t[1] == member for t in references)) and any(t[1] is None for t in references):
            member = None
        result.add((group, member, classification))
    return result

def actual(run):
    return [{**item, "groupID": group["groupID"]} for group in run.get("detections", []) for item in group["evidence"]]

def fraction(n, d):
    return {"n": n, "d": d, "value": n / d if d else None}

def measure(tp, fp, fn):
    return dict(tp=tp, fp=fp, fn=fn, precision=fraction(tp, tp + fp), recall=fraction(tp, tp + fn),
                f1=fraction(2*tp, 2*tp + fp + fn))

def unique_refs(items):
    return list({key(item): item for item in items}.values())

def score_reference(run, expected):
    """Historical closed-reference atom definition, for paired old-only comparisons."""
    expected = {key(i) for i in expected if i.get("status") != "unscorable"}
    predicted = atoms(actual(run), expected)
    p_exp = {p for p in expected if p[2] in claims[:2]}
    p_pred = {p for p in predicted if p[2] in claims[:2]}
    return dict(expected=len(expected), captured=sum(any(x[:2] == t[:2] for x in predicted) for t in expected),
                correct=len(expected & predicted), tp=len(p_exp & p_pred), fp=len(p_pred-p_exp), fn=len(p_exp-p_pred))

def has_phrase(text, term):
    return bool(term and re.search(r"(?<!\w)" + r"\s+".join(map(re.escape, term.split())) + r"(?!\w)", text))

def edit_distance(a, b):
    previous = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        row = [i]
        for j, y in enumerate(b, 1):
            row.append(min(previous[j]+1, row[-1]+1, previous[j-1]+(x!=y)))
        previous = row
    return previous[-1]

def timing(values):
    if not values:
        return {"n": 0, "medianSeconds": None, "p95Seconds": None}
    values = sorted(values)
    return dict(n=len(values), medianSeconds=statistics.median(values), p95Seconds=values[math.ceil(.95*len(values))-1])

def csv_output(path, rows):
    columns = list(dict.fromkeys(k for row in rows for k in row))
    with path.open("x", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, columns, delimiter=";")
        writer.writeheader()
        writer.writerows(rows)

def v3_references(row, label_atoms):
    result = []
    for field, claim in zip(("Allergens", "Trace", "NegativeClaim"), claims):
        for label in (part.strip() for part in row[field].split(",")):
            if label in {"", "Belirtilmemiş"}:
                continue
            if label == "Doğrulanamadı":
                result.append(dict(label=label, groupID=None, memberID=None,
                                   classification=claim, source=field, status="unscorable"))
                continue
            group, member = label_atoms[norm(label)]
            result.append(dict(label=label, groupID=group, memberID=member, classification=claim, source=field))
    return result

def phase1_comparison(runs, phase_path):
    phase = read_json(phase_path)
    prior = {(r["image"], r["mode"]): r for r in phase["perRun"]}
    current = {(r["image"], r["mode"]): r for r in runs if r["dataset"] in {"dataset", "dataset_v2"}}
    if len(prior) != len(phase["perRun"]) or current.keys() != prior.keys():
        raise ValueError("Phase 1 and current legacy run keys differ")
    fields = ("status", "rawOCR", "normalizedOCR", "detections", "adjudicatedPredictions")
    changes = []
    counts = {"phase1": Counter(), "current": Counter()}
    transitions = Counter()
    for pair, before in prior.items():
        after = current[pair]
        left, right = ({key(x): x for x in r["comparison"]} for r in (before, after))
        eligibility = lambda ref: {k: (v["termEligible"], v["contextEligible"]) for k, v in ref.items()}
        if eligibility(left) != eligibility(right):
            raise ValueError(f"Phase 1 reference atoms or eligibility differ for {pair}")
        differing = [k for k in fields if before[k] != after[k]]
        atoms_changed = []
        for atom, l in left.items():
            r = right[atom]
            if l["contextEligible"]:
                counts["phase1"][l["status"]] += 1
                counts["current"][r["status"]] += 1
                transitions[(l["status"],r["status"])] += 1
            if l["status"] != r["status"]:
                atoms_changed.append(dict(atom=atom, phase1=l["status"], current=r["status"]))
        if differing or atoms_changed:
            changes.append(dict(image=pair[0], mode=pair[1], changedFields=differing, changedAtoms=atoms_changed))
    rates = {k: fraction(c["correct"], c.total()) for k, c in counts.items()}
    if rates["phase1"] != phase["simulatorMetrics"]["total"]["all"]["correctContext"]:
        raise ValueError("Phase 1 recorded aggregate differs from its run-level reference")
    return dict(runs=len(prior), correctContext=rates, contextStates=counts,
                parity={k: sum(prior[p][k] == current[p][k] for p in prior) for k in fields},
                contextTransitions=[dict(phase1=a, current=b, count=n) for (a,b),n in sorted(transitions.items())],
                changes=changes, phase1SHA256=sha(phase_path))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("replay", type=Path)
    parser.add_argument("manual_checks", nargs="?", type=Path)
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--manifest", type=Path, default=new / "development_manifest.csv")
    parser.add_argument("--output-stem")
    parser.add_argument("--phase1-reference", type=Path)
    parser.add_argument("--provenance", type=Path)
    args = parser.parse_args()
    capture = read_json(args.capture)
    replay_path = args.replay
    replay = read_json(replay_path) if replay_path.exists() and replay_path.stat().st_size else {}
    manual_checks = read_json(args.manual_checks) if args.manual_checks else [{
        "image": "IMG_8563.JPG", "group": "milk", "member": "dairy-products",
        "classification": "unresolved", "contextPattern": "yogurt veya dondurma",
        "reason": "Tüketim önerisi. Fotoğrafta yoğurt ve dondurma mavi servis panelinde. Bu belirsiz aday kesin yanlış beyan değildir.",
    }]
    adjudicated = {(a["image"],a["group"],a.get("member"),a["classification"]): a for a in manual_checks}
    manifest = read_csv(args.manifest)
    manifest_hash = sha(args.manifest)
    if args.provenance:
        if "configuration" in capture:
            raise ValueError("Provenance sidecar is only for raw captures without recorded configuration")
        provenance = read_json(args.provenance)
        if provenance["rawSimulatorSHA256"] != sha(args.capture) or provenance["referenceReplaySHA256"] != sha(replay_path):
            raise ValueError("Raw capture or replay hash does not match provenance")
        capture["retrospectiveProvenance"] = provenance
    validation_config = capture.get("configuration", capture.get("retrospectiveProvenance", {}))
    if validation_config.get("manifestSHA256") != manifest_hash:
        raise ValueError("Capture manifest hash does not match evaluation manifest")
    faces = {r["Image"]:r for r in manifest}
    modes = ("original","grayscale","enhanced")
    if not faces or len(faces) != len(manifest) or any(r["Split"] != "development" for r in manifest):
        raise ValueError("Expected a nonempty development-only manifest with unique images")
    if len({(r["Dataset"], r["ID"]) for r in manifest}) != len(manifest):
        raise ValueError("Duplicate dataset/ID in manifest")
    expected = {(name,m) for name in faces for m in modes}
    if len(capture["runs"]) != len(expected) or {(r["image"],r["mode"]) for r in capture["runs"]} != expected:
        raise ValueError("Capture must contain one run per manifest image and mode")
    if replay and set(replay) != set(faces):
        raise ValueError("Replay does not match manifest images")
    combined = any(r["Dataset"] == "dataset_v3" for r in manifest)
    before = read_json(latest)
    historical = {(r["image"],r["mode"]):r for r in before["runs"]}
    facts = read_json(new / "validation_report.json")
    references = {r["image"]:r for r in facts["records"] if r["image"] in faces}
    annotations = {}
    for dataset in {r["Dataset"] for r in manifest}:
        if dataset not in {"dataset", "dataset_v2", "dataset_v3"}:
            raise ValueError(f"Unsupported reference dataset: {dataset}")
        source = desktop / dataset / "labels.csv"
        source_hash = sha(source)
        rows = {r["Image"]: r for r in read_csv(source)}
        for face in (r for r in manifest if r["Dataset"] == dataset):
            if face["ReferenceFile"] != f"{dataset}/labels.csv" or face["ReferenceSHA256"] != source_hash:
                raise ValueError(f"Label source hash or path mismatch: {source}")
            row = rows[face["Image"]]
            if dataset != "dataset" and (any(row[k] != face[k] for k in ("ID","ProductID")) or
                                         row["Split"] not in ({"development", ""} if dataset == "dataset_v2" else {"development"})):
                raise ValueError(f"Label identity or split mismatch: {face['Image']}")
            annotations[face["Image"]] = row
    if references.keys() != {r["Image"] for r in manifest if r["Dataset"] == "dataset_v2"}:
        raise ValueError("V2 validation records do not match the manifest")
    annotations_review = read_csv(new/"annotation_review.csv")
    proposal = next(r for r in annotations_review if r["ID"]=="52" and r["Status"]=="Onay bekleyen düzeltme")
    issues = [a for a in annotations_review if a["Field"]!="Record"]
    if combined:
        issues = [a for a in issues if a["Image"] in faces]
    issues_by_image=defaultdict(list)
    for a in issues:
        if a["Image"] in faces:
            issues_by_image[a["Image"]].append(a)
    knowledge = read_json(catalog_path)["allergens"]
    keywords = {}
    for a in knowledge:
        keywords[a["id"],None] = {x["value"] for x in a["terms"] if x["language"]=="tr"}
        for m in a["members"]:
            words={x["value"] for x in m["terms"] if x["language"]=="tr"}
            keywords[a["id"],m["id"]]=words
            keywords[a["id"],None].update(words)
    # Map approved label fields independently of detector output and manual-text replay.
    label_atoms = {norm(m["name"]): (g["id"],m["id"]) for g in knowledge for m in g["members"]}
    label_atoms.update({norm(label): (group, None) for label, group in {
        "Gluten": "gluten-cereals", "Yumurta": "eggs", "Yer fıstığı": "peanuts",
        "Soya": "soybeans", "Süt": "milk", "Sert kabuklu meyveler": "tree-nuts",
        "Kereviz": "celery", "Hardal": "mustard", "Susam": "sesame",
        "Kükürt dioksit ve sülfitler": sulfite,
    }.items()})
    label_atoms.update({norm(label): atom for label, atom in {
        "Kabuklular (Karides)": ("crustaceans","shrimp"), "Yumuşakçalar (Kalamar)": ("molluscs","squid"),
        "Yumuşakçalar (Midye)": ("molluscs","mussel"),
    }.items()})
    errors=[]
    observed=[]
    legacy_now=[]
    legacy_before=[]
    stem = args.output_stem
    if stem and not re.fullmatch(r"[A-Za-z0-9_-]+", stem):
        raise ValueError("Output stem must be a filename stem")
    artifact_names = ([f"{stem}{suffix}" for suffix in (".json",".md","-errors.csv","-metrics.csv")] if stem else
                      ["expanded-baseline-v1-2026-12-17.json", "expanded-baseline-v1-2026-12-17.md",
                       "expanded-baseline-v1-errors.csv", "expanded-baseline-v1-metrics.csv"])
    if any((out / name).exists() for name in artifact_names):
        raise FileExistsError("Expanded baseline output already exists")

    for run in capture["runs"]:
        image,mode=run["image"],run["mode"]
        face,ann=faces[image],annotations[image]
        old=face["Dataset"]=="dataset"
        row_id=int(face["ID"])
        case_issues=issues_by_image[image]
        if old:
            old_run=historical[image,mode]
            assert old_run["annotation"]==ann
            ref=old_run["expected"]
            if run["status"] in {"completed","emptyOCR"} and old_run["status"] in {"completed","emptyOCR"}:
                legacy_now.append(score_reference(run,ref))
                legacy_before.append(score_reference(old_run,ref))
            run["legacyParity"]={k: run.get(k)==old_run.get(k) for k in ("rawOCR","normalizedOCR","detections")}
        elif face["Dataset"] == "dataset_v2":
            ref=[]
            for field,claim in zip(("Allergens","Trace","NegativeClaim"),claims):
                terms=references[image]["annotations"][field]["terms"]
                ref.extend(dict(label=t["term"], groupID=t["group_id"], memberID=t["member_id"],
                                classification=claim,source=field,**({"status":"unscorable"} if t["group_id"] is None else {})) for t in terms)
        else:
            ref = v3_references(ann, label_atoms)
        evidence=actual(run)
        run.update(dataset=face["Dataset"],productID=face["ProductID"],annotation=ann,referenceScope=face["ReferenceScope"],
                   referenceReplay=replay.get(image), expected=ref, comparison=[], adjudicatedPredictions=[],
                   referenceFieldStates={c:ann[c] for c in ("Allergens","Trace","NegativeClaim") if c in ann})
        if run["status"] not in {"completed","emptyOCR"}:
            continue
        if run["imageMetadata"]["sha256"] != face["ImageSHA256"]:
            raise ValueError(f"Captured image hash mismatch: {image}")
        scorable=[i for i in unique_refs(ref) if i.get("status")!="unscorable"]
        predicted=atoms(evidence,[key(i) for i in scorable])
        normalized=run["normalizedOCR"]
        manual=norm(ann["Text"])
        ocr_words=re.findall(r"\b\w+\b",normalized)
        ocr_windows=defaultdict(set)
        for n in (1,2,3):
            ocr_windows[n].update(" ".join(ocr_words[j:j+n]) for j in range(len(ocr_words)-n+1))

        def emit(kind, target, status, causes, context="", cues=""):
            errors.append(dict(dataset=face["Dataset"], image=image, id=face["ID"], productID=face["ProductID"],
                               mode=mode, quality=ann["Quality"], productCategory=ann["Category"], group=target[0],
                               member=target[1], classification=target[2], kind=kind, status=status,
                               causes=" | ".join(causes), context=context, evidence=cues))

        for item in unique_refs(ref):
            t=key(item)
            if item.get("status")=="unscorable":
                emit("referenceExcluded",t,"unverifiable",["Ground truth belirsizliği"],cues=item["label"])
                continue
            related=[p for p in predicted if p[:2]==t[:2]]
            # Trace in one truncated row still has visible supporting terms. Exclude only the two summarized terms on ID 44.
            is_v2 = face["Dataset"] == "dataset_v2"
            excluded_context = t[0]==sulfite or (is_v2 and (
                (row_id==44 and t[2]=="mayContain" and t[0] in {"peanuts","gluten-cereals"}) or
                (row_id in {65,66} and t[0]=="gluten-cereals")))
            excluded_term = is_v2 and row_id==44 and t[2]=="mayContain" and t[0] in {"peanuts","gluten-cereals"}
            state = "correct" if t in related else "missing" if not related else "unresolved" if all(p[2]=="unresolved" for p in related) else "wrongContext"
            result={**item,"status":state,"termEligible":not excluded_term,"contextEligible":not excluded_context,
                    "actualClassifications":sorted({p[2] for p in related})}
            run["comparison"].append(result)
            observed.append((run,t[0],"reference",result))
            if excluded_context:
                emit("referenceExcluded",t,"contextUnscorable",["Ground truth belirsizliği"],cues="Toplam SO₂ doğrulanmadı" if t[0]==sulfite else "Beyan kapsamı doğrulanmadı")
            if state=="correct" or excluded_context or excluded_term:
                continue
            replay_exact=[p for p in replay.get(image,[]) if identity_match(t,key(p)) and p["classification"]==t[2]]
            names=keywords.get(t[:2],set())|{norm(item["label"])}
            anchors=sorted({p["matchedText"] for p in replay_exact if p.get("matchedText")}|
                           {phrase for phrase in names if has_phrase(manual,phrase)},key=lambda p:(-len(p),p))
            exact=[phrase for phrase in anchors if has_phrase(normalized,phrase)]
            findings=[p for p in evidence if identity_match(t,key(p))]
            causes=[]
            cue=[]
            if findings and any(p["matchKind"]!="fuzzy" for p in findings):
                causes.append("Doğru terimde bağlam sınıfı eksik")
            elif exact and not findings:
                causes.append("OCR metninde tam terim var, eşleşme yok")
            if not exact and anchors:
                compact=[(a,b) for a in anchors for n in (1,2,3) for b in ocr_windows[n]
                         if a!=b and a.replace(" ","")==b.replace(" ","")]
                if compact:
                    a,b=min(compact)
                    causes.append("Kelime birleşmesi veya bölünmesi")
                    cue.append(f"{a} → {b}")
                elif findings and all(p["matchKind"]=="fuzzy" for p in findings):
                    causes.append("OCR karakter hatası")
                    cue.extend(f"{p['term']} → {p['ocrMatch']}" for p in findings)
                else:
                    close=set()
                    for a in anchors:
                        if len(a)<5: continue
                        for b in ocr_windows[len(a.split())]:
                            if abs(len(a)-len(b))<=1 and edit_distance(a,b)==1:
                                close.add((a,b))
                    if len(close)==1:
                        a,b=next(iter(close))
                        cue.append(f"Olası karakter farkı: {a} → {b}; hizalama doğrulanmadı")
                    if replay_exact and not close:
                        causes.append("OCR metninde dayanak terim bulunamadı")
            if replay_exact:
                cue.append("Manuel metin tekrarında doğru sınıf")
            for p in findings:
                context=p.get("context","")
                if t[2]=="mayContain" and "\n" in context:
                    cue.append("Gözlenen çok satırlı ihtiyati bağlam")
                if "(" in context or "[" in context:
                    cue.append("Gözlenen parantezli bileşik içerik")
            if re.search(r"\b(ingredients|allergen warning|may contain|zutaten)\b",normalized):
                cue.append("Gözlenen çok dilli etiket")
            if ann["Quality"]=="Zor":
                cue.append("Zor kalite, nedensellik doğrulanmadı")
            if not causes:
                causes.append("Kök neden doğrulanamadı")
            emit("referenceMiss",t,state,causes," | ".join(dict.fromkeys(p.get("context","") for p in findings))," | ".join(dict.fromkeys(cue)))

        for p in sorted(predicted,key=lambda p:(p[0],p[1] or "",p[2])):
            matched=[x for x in run["comparison"] if key(x)==p]
            if matched and any(x["contextEligible"] for x in matched):
                continue
            if p[2]=="unresolved" and any(x[:2]==p[:2] for x in map(key,scorable)):
                continue
            applicable=[e for e in evidence if key(e)==p or (p[1] is None and e["groupID"]==p[0] and e["classification"]==p[2])]
            review=adjudicated.get((image,*p))
            # An adjudication may be scoped to OCR evidence, rather than every mode on the same image.
            if review and (not applicable or not all(re.search(review["contextPattern"],e.get("context","")) for e in applicable)):
                review=None
            fuzzy=bool(applicable) and all(e["matchKind"]=="fuzzy" for e in applicable)
            group_only = p[1] is None and any(t["groupID"] == p[0] and t.get("memberID")
                                              for t in scorable) and p[2] == "unresolved"
            state=("confirmedFalse" if review else "thresholdUnknown" if p[0]==sulfite else
                   "compatibleGroupOnly" if group_only else "unadjudicated")
            prediction=dict(groupID=p[0],memberID=p[1],classification=p[2],status=state,fuzzy=fuzzy)
            run["adjudicatedPredictions"].append(prediction)
            observed.append((run,p[0],"prediction",prediction))
            emit("fuzzyCandidate" if fuzzy else "prediction",p,state,
                 [review["reason"]] if review else ["Üye özgüllüğü eksik"] if group_only else ["Ground truth belirsizliği"]," | ".join(e["context"] for e in applicable),
                 " | ".join(f"{e['term']} ← {e['ocrMatch']}" for e in applicable))
        for e in evidence:
            if e["groupID"] is None:
                emit("unmappedCandidate",key(e),"unadjudicated",["Ground truth belirsizliği"],e.get("context",""),e["ocrMatch"])

    if args.preview:
        print(json.dumps([e for e in errors if e["kind"] in {"prediction","fuzzyCandidate"}],ensure_ascii=False,indent=2))
        return

    def summarize(group, runs):
        refs=[v for _,_,kind,v in group if kind=="reference"]
        terms=[v for v in refs if v["termEligible"]]
        contexts=[v for v in refs if v["contextEligible"]]
        predicted=[v for _,_,kind,v in group if kind=="prediction"]
        scored={}
        for claim in claims:
            expected=[v for v in contexts if v["classification"]==claim]
            tp=sum(v["status"]=="correct" for v in expected)
            fp=sum(v["status"]=="confirmedFalse" and v["classification"]==claim for v in predicted)
            unknown=sum(v["status"]!="confirmedFalse" and v["classification"]==claim for v in predicted)
            scored[claim]={**measure(tp,fp,len(expected)-tp), "predictionsUnadjudicated":unknown,
                           "predictionCoverage":fraction(tp+fp,tp+fp+unknown)}
        return dict(
            runs=len(runs),images=len({r["image"] for r in runs}), productGroups=len({r["productID"] for r in runs}),
            statuses=dict(Counter(r["status"] for r in runs)),
            termCapture=fraction(sum(v["status"]!="missing" for v in terms),len(terms)),
            correctContext=fraction(sum(v["status"]=="correct" for v in contexts),len(contexts)),
            referenceUnresolved=sum(v["status"]=="unresolved" for v in contexts),
            referenceMissed=sum(v["status"]=="missing" for v in terms),
            contextMissing=sum(v["status"]=="missing" for v in contexts),
            wrongContext=sum(v["status"]=="wrongContext" for v in contexts),
            termExcluded=len(refs)-len(terms), contextExcluded=len(refs)-len(contexts),
            claims=scored,
            confirmedFalseFuzzy=sum(v["fuzzy"] and v["status"]=="confirmedFalse" for v in predicted),
            unadjudicatedFuzzy=sum(v["fuzzy"] and v["status"]!="confirmedFalse" for v in predicted),
            timing={key:timing([r[section][field] if section else r[field] for r in runs
                               if field in (r.get(section,{}) if section else r)])
                    for key,section,field in [
                        ("vision","structuredOCR","visionDurationSeconds"),
                        ("ocrWithPreprocessing","structuredOCR","totalDurationSeconds"),
                        ("normalizeDetect",None,"normalizeDetectSeconds"),
                        ("pipeline",None,"pipelineSeconds")]})

    runs=capture["runs"]
    dimensions={"total":{"all":summarize(observed,runs)}}
    for field,field_fn in {
        "dataset":lambda r:r["dataset"], "mode":lambda r:r["mode"], "quality":lambda r:r["annotation"]["Quality"],
        "productCategory":lambda r:r["annotation"]["Category"], "image":lambda r:r["image"],
        "productGroup":lambda r:r["productID"],
        "datasetAndMode":lambda r:f"{r['dataset']} / {r['mode']}",
    }.items():
        runs_by=defaultdict(list)
        obs_by=defaultdict(list)
        for r in runs:
            runs_by[field_fn(r)].append(r)
        for o in observed:
            obs_by[field_fn(o[0])].append(o)
        dimensions[field]={k:summarize(obs_by[k],rs) for k,rs in sorted(runs_by.items())}
    dimensions["allergen"]={}
    for g in knowledge:
        group=[o for o in observed if o[1]==g["id"]]
        touched={id(r):r for r,_,_,_ in group}
        dimensions["allergen"][g["id"]]=summarize(group,list(touched.values()))

    cohorts=defaultdict(list)
    for face in manifest:
        cohorts[face["ProductID"]].append(face)
    representatives={k:min(v,key=lambda f:(f["ReferenceScope"] in {"Partial","CompanionChecked","CompanionCompleted"},manifest.index(f)))["Image"] for k,v in cohorts.items()}
    rep_names=set(representatives.values())
    rep_metrics={}
    for m in modes:
        rep_metrics[m]=summarize([o for o in observed if o[0]["image"] in rep_names and o[0]["mode"]==m],
                                 [r for r in runs if r["image"] in rep_names and r["mode"]==m])
    dimensions["productRepresentativeByMode"]=rep_metrics

    controls=[r for r in runs if faces[r["image"]]["NegativeControl"]=="LabelScoped"]
    control_summary={
        "images": sorted({r["image"] for r in controls}), "runs":len(controls),
        "runsWithoutContainsOrMayContain":sum(not any(e["classification"] in claims[:2] for e in actual(r)) for r in controls),
        "runsWithoutAnyClaims":sum(not any(e["classification"] in claims for e in actual(r)) for r in controls),
        "runsWithUnresolved":sum(any(e["classification"]=="unresolved" for e in actual(r)) for r in controls),
        "details":[dict(image=r["image"],mode=r["mode"],status=r["status"],
                        evidence=[{k:e[k] for k in ["groupID","term","ocrMatch","context","classification","matchKind"]} for e in actual(r)]) for r in controls],
    }
    def legacy_total(rows):
        c=Counter()
        for r in rows:
            c.update(r)
        return dict(runs=len(rows), **{k: c[k] for k in ("expected","captured","correct","tp","fp","fn")},
                    positive=measure(c["tp"],c["fp"],c["fn"]))
    legacy=dict(prior=legacy_total(legacy_before),current=legacy_total(legacy_now),
                parity={k:sum(r["legacyParity"][k] for r in runs if "legacyParity" in r) for k in ("rawOCR","normalizedOCR","detections")})
    comparable=[r for r in runs if r.get("legacyParity",{}).get("normalizedOCR")]
    baseline_2026_12_14 = read_json(root / "Evaluation/full-baseline-2026-12-14.json")
    legacy["initialBaseline"] = baseline_2026_12_14["metrics"]["total"]
    legacy["differentDetectionGivenIdenticalNormalized"]=[dict(image=r["image"],mode=r["mode"]) for r in comparable if not r["legacyParity"]["detections"]]
    causes=Counter(c for e in errors if e["kind"]=="referenceMiss" for c in e["causes"].split(" | "))
    reasons=Counter(c for e in errors if e["kind"]=="referenceExcluded" for c in e["causes"].split(" | "))
    review_summary=dict(total=len(issues),development=sum(a["Image"] in faces for a in issues),
                        byStatus=dict(Counter(a["Status"] for a in issues)),
                        byField=dict(Counter(a["Field"] for a in issues)),
                        bySplit=dict(Counter(a["Split"] for a in issues)))
    sulfite_cases=[dict(image=r["image"],dataset=r["dataset"],mode=r["mode"],
        expectedLabels=[x["label"] for x in r["expected"] if x.get("groupID")==sulfite],
        evidence=[x for x in actual(r) if x["groupID"]==sulfite],
        knownAdditiveNotes=[a["VisualEvidence"] for a in issues_by_image[r["image"]] if a["Status"]=="SO₂ miktarı doğrulanamadı"])
        for r in runs if any(x.get("groupID")==sulfite for x in r["expected"]) or any(x["groupID"]==sulfite for x in actual(r))
        or any(a["Status"]=="SO₂ miktarı doğrulanamadı" for a in issues_by_image[r["image"]])]
    repeats=[dict(productID=k,images=[f["Image"] for f in fs],referenceRepresentative=representatives[k],
                  modes={m:{f["Image"]:summarize([o for o in observed if o[0]["image"]==f["Image"] and o[0]["mode"]==m],
                                         [r for r in runs if r["image"]==f["Image"] and r["mode"]==m])
                           for f in fs} for m in modes}) for k,fs in cohorts.items() if len(fs)>1]
    taxonomy=["OCR metninde dayanak terim bulunamadı","OCR karakter hatası","Kelime birleşmesi veya bölünmesi",
              "Bilgi tabanında eksik terim","OCR metninde tam terim var, eşleşme yok","Fuzzy Matching yetersizliği","Doğru terimde bağlam sınıfı eksik",
              "Çok satırlı ihtiyati beyan","Parantezli bileşik içerik","Çok dilli etiket","Yanlış okuma sırası","Görüntü kalitesi","Ground truth belirsizliği"]
    misses=[e for e in errors if e["kind"]=="referenceMiss"]
    replay_summary={
        "fuzzyEvidence":sum(e["matchKind"]=="fuzzy" for r in runs for e in actual(r)),
        "missesRecoveredOnManualText":sum("Manuel metin tekrarında doğru sınıf" in e["evidence"] for e in misses),
        "contextRecoveredOnManualText":sum("Manuel metin tekrarında doğru sınıf" in e["evidence"] and
                                            "Doğru terimde bağlam sınıfı eksik" in e["causes"] for e in misses),
        "descriptiveFlags":{flag:sum(flag in e["evidence"] for e in misses) for flag in (
            "Gözlenen çok satırlı ihtiyati bağlam","Gözlenen parantezli bileşik içerik",
            "Gözlenen çok dilli etiket","Zor kalite")}
    }
    methodology={
        "term": "Expected catalog atom (regulatory group and member when named), one per claim type per photo/mode; any supported context counts for capture.",
        "context": "Exact expected classification from evidence, including independent conflict evidence. Unknown SO2 threshold and explicitly uncertain contexts excluded.",
        "specificity": "Historical atom policy preserves explicitly annotated members; a generic group is used for unmatched member granularity only if annotated generically.",
        "precision": "TP/(TP+adjudicated FP). Predictions outside known reference remain unadjudicated unless explicitly reviewed. Conditional precision is not overall precision.",
        "recall": "TP/(TP+FN) among eligible expected claims. F1 uses conditional precision. Null means zero denominator.",
        "product": "The fixed representative selected before outcome inspection is scored separately per mode. Other photos and all three modes are repeated observations.",
        "timing": "Pipeline = OCR including ImagePrep plus TextPrep and detector. Simulator file loading, rendering UI and JSON capture excluded.",
        "cerWer": None,
        "unsupportedFailureCauses": [c for c in taxonomy if not causes[c] and c!="Ground truth belirsizliği"],
    }
    capture["auditInputsSHA256"]={p.name:sha(p) for p in (
        new/"annotation_review.csv",new/"validation_report.json",new/"evaluation_protocol.md",
        new/"final_validation_report.md",latest,Path(__file__))}
    if args.phase1_reference:
        capture["phase1Comparison"] = phase1_comparison(runs, args.phase1_reference)
    capture.update(metrics=dimensions, methodology=methodology, historicalComparison=legacy, negativeControls=control_summary,
                   productRepresentatives=representatives, repeatedProducts=repeats, annotationReview=review_summary,
                   proposedTextCorrection=proposal, sulfiteCases=sulfite_cases, causeCounts=dict(causes),
                   excludedReferenceCauses=dict(reasons), referenceReplayAvailable=bool(replay),
                   adjudication=manual_checks, diagnosticSummary=replay_summary, referenceHashes={r["ReferenceFile"]:r["ReferenceSHA256"] for r in manifest})
    metric_rows=[]
    def metric(scope,key,metric,val):
        metric_rows.append(dict(scope=scope,key=key,metric=metric,numerator=val.get("n"),denominator=val.get("d"),value=val["value"] if val["value"] is not None else "N/A"))
    for scope, values in dimensions.items():
        for label,v in values.items():
            for k in ("runs","images","productGroups","referenceUnresolved","referenceMissed","contextMissing","wrongContext","termExcluded","contextExcluded","confirmedFalseFuzzy","unadjudicatedFuzzy"):
                metric(scope,label,k,dict(value=v[k]))
            for k in ("termCapture","correctContext"):
                metric(scope,label,k,v[k])
            for claim,stats in v["claims"].items():
                for k,item in stats.items():
                    metric(scope,label,f"{claim}/{k}",item if isinstance(item,dict) else dict(value=item))
            for stage,stats in v["timing"].items():
                for k,vv in stats.items():
                    metric(scope,label,f"timing/{stage}/{k}",dict(value=vv))
    for version,result in legacy.items():
        if version not in {"prior","current"}: continue
        for k in ("runs","expected","captured","correct","tp","fp","fn"):
            metric("historicalLegacy",version,k,dict(value=result.get(k, 0)))
        for k in ("precision","recall","f1"):
            metric("historicalLegacy",version,k,result["positive"][k])
    for k,v in causes.items():metric("failureCause","all",k,dict(value=v))
    if "phase1Comparison" in capture:
        paired = capture["phase1Comparison"]
        for k,v in paired["correctContext"].items():
            metric("phase1Paired",k,"correctContext",v)
        for k,n in paired["parity"].items():
            metric("phase1Paired","parity",k,fraction(n,paired["runs"]))
    metric("negativeControls","all","withoutContainsOrMayContain",fraction(control_summary["runsWithoutContainsOrMayContain"],len(controls)))
    metric("negativeControls","all","withoutAnyClaims",fraction(control_summary["runsWithoutAnyClaims"],len(controls)))
    metric("ocrTranscription","all","CER",dict(value=None))
    metric("ocrTranscription","all","WER",dict(value=None))
    csv_output(out/artifact_names[2],errors)
    csv_output(out/artifact_names[3],metric_rows)
    with (out/artifact_names[0]).open("x",encoding="utf-8") as f:
        json.dump(capture,f,ensure_ascii=False,indent=2)
    report(out/artifact_names[1],capture,issues,taxonomy,causes,reasons)

def report(path,payload,issues,taxonomy,causes,reasons):
    dims=payload["metrics"]
    total=dims["total"]["all"]
    legacy=payload["historicalComparison"]
    combined = "dataset_v3" in dims["dataset"]
    provenance = payload.get("retrospectiveProvenance")
    def pct(item):
        if item["value"] is None:
            return f"N/A ({item['n']}/{item['d']})"
        return f"{item['n']}/{item['d']} (%{100*item['value']:.1f})"
    def compact(r):
        return f"{r['runs']} | {pct(r['termCapture'])} | {pct(r['correctContext'])} | {r['referenceUnresolved']} | {r['referenceMissed']}"
    def table(mapping):
        return ["| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |",
                "|---|---:|---:|---:|---:|---:|",*(f"| {k} | {compact(v)} |" for k,v in mapping.items())]
    environment = payload["environment"]
    date = payload["recordedAt"][:10]
    environment_details = (f"Ortam {environment['device']}, iOS {environment['runtime']}. "
                           "Derleme girdileri ve donmuş manifest için sonradan doğrulanan hash’ler JSON’da."
                           if provenance else
                           f"Ortam {environment['device']}, iOS {environment['runtime']}, "
                           f"{payload['configuration']['xcode'].replace(chr(10),' / ')}. "
                           f"Git tabanı {payload['configuration']['commit']}. Kaynak ve manifest özetleri JSON’da.")
    group_label = "geçici ürün grubu" if combined else "ürün grubu"
    lines=["# Birleşik geliştirme baseline’ı" if combined else "# Genişletilmiş geliştirme veri seti başlangıç ölçümü",
           "", f"{date} · Dondurulmuş geliştirme manifesti", "",
           f"**{total['runs']} koşu, {total['images']} fotoğraf, {total['productGroups']} {group_label}.** Durumlar {total['statuses']}. Ölçüm yalnızca geliştirme kümesini kapsıyor.",
           "",
           environment_details,
           "",
           "Üretim yoluyla aynı Vision sırası ve birincil aday, Core Image modları, TextPrep, katalog ve exact/fuzzy bağlam kuralları kullanıldı. Geometrik sıralama ve bölgesel yeniden OCR deneyleri üretim çağrısında kapalı. Alternatifler üretim çağrısındaki gibi istenmedi.",
           ""]
    if provenance:
        lines.extend(["Ham Simulator JSON’u çalıştırma anına ait kaynak, manifest veya yapılandırma hash’leri içermiyor. "
                      "Ham çıktı ve replay arşivlerinin hash’leri, geçici runner ve ikili dosya eşleşmeleri, manifest ve güncel kaynak hash’leri sonradan kaydedildi. "
                      "Replay’in içerdiği metinler etiketlerle eşleştirildi. Replay JSON’unda çalıştırma anına ait kaynak hash’i bulunmuyor.", ""])
    if combined:
        lines.extend(["V3 ID 6 (IMG_8718.JPG, V3-P006) ve V2 P075 (IMG_8601.JPG, IMG_8602.JPG) geliştirme kümesinde. "
                      "Ürün örtüşmesi teyit edilmedi. Manifestte ürün kimlikleri ayrı ve grup sayısı geçici. "
                      "V3 referansları onaylı üç beyan sütunundan katalog grubuna ve açıkça belirtilmiş üyeye eşlendi. "
                      "Kısmi panellerde görünen etiket kanıtı puanlandı. Doğrulanamadı işaretli alan payda dışında kaldı.", ""])
    if paired := payload.get("phase1Comparison"):
        rates = paired["correctContext"]
        parity = paired["parity"]
        lines.extend(["## Context V3 Faz 1 ile eşleştirilmiş karşılaştırma", "",
                      f"Aynı {paired['runs']} fotoğraf-mod çifti ve aynı uygun referans atomları üzerinde Faz 1 "
                      f"{pct(rates['phase1'])}, birleşik koşunun ortak bölümü {pct(rates['current'])} doğru bağlam.",
                      f"Ham OCR {parity['rawOCR']}, normalize OCR {parity['normalizedOCR']}, tespit kanıtı {parity['detections']} "
                      f"ve tahmin değerlendirmesi {parity['adjudicatedPredictions']} koşuda eşit. "
                      f"Koşu durumu, kanıtı veya referans sonucu değişen kayıt sayısı {len(paired['changes'])}. "
                      "Birleşik ve V3 satırları kendi referans kapsamlarıyla verildi.", ""])
    lines.extend(["## Fotoğraf × mod", "",*table({"Birleşik":total,**dims["dataset"],**dims["mode"]}),
           "", "### Veri seti ve mod", "",*table(dims["datasetAndMode"]),
           "", "### Görüntü kalitesi", "",*table(dims["quality"]),
           "", "### Alerjen kategorisi", "",*table(dims["allergen"]),
           "", "### Ürün kategorisi", "",*table(dims["productCategory"]),
           "", "## Puanlama ve beyanlar", "",
           "Referans birimi, elle etiketlenmiş grup, belirtilmişse üye ve beyan sınıfıdır. Her fotoğraf ve modda aynı birim bir kez sayıldı. Terim yakalama için bağlam sınıfı aranmadı. Belirsiz kanıt doğru bağlam sayılmadı. Doğru bağlam paydası, uygun referans beyanlarının toplamı. Çelişkili sonuçlar kanıt düzeyinde ayrı tutuldu.",
           "",
           f"Terim paydasına alınmayan eşlenmiş referans: {total['termExcluded']}. Bağlam paydasına alınmayan eşlenmiş referans: {total['contextExcluded']}. Türü eşlenemeyen ve CSV alanı doğrulanamayan kayıtlar kesin sınıf olmadı. Sülfit bileşenleri terim yakalamada izlenir. SO₂ eşiği belirsizken bağlam doğruluğuna katılmaz. ID 44’te yer fıstığı ve gluten ihtiyati kapsamı ile ID 65–66’da buğday lifinden çıkarılan gluten kapsamı bağlam puanı dışında.",
           "",
           "Precision yalnız doğrulanmış ve değerlendirilebilir tahminleri kullanır. Referans dışı ancak doğrulanamayan tahminler ayrıca sayılır. Koşullu F1 bu precision ve etiketli beyan recall’uyla hesaplandı. N/A sıfır paydayı gösterir.",
           "",
           f"Bağlam paydasında {total['referenceUnresolved']} yalnız belirsiz, {total['contextMissing']} kanıtsız, {total['wrongContext']} yanlış bağlam var. "
           f"Terim paydasında kanıtsız atom sayısı {total['referenceMissed']}. Değerlendirme kapsamı, karar verilen kesin tahminlerin bütün kesin tahminlere oranı.",
           "",
           "| Sınıf | TP | Doğrulanmış yanlış | FN | Koşullu Precision | Recall | Koşullu F1 | Kapsam | Karara bağlanamayan tahmin |",
           "|---|---:|---:|---:|---:|---:|---:|---:|---:|"])
    for k,s in total["claims"].items():
        lines.append(f"| {k} | {s['tp']} | {s['fp']} | {s['fn']} | {pct(s['precision'])} | {pct(s['recall'])} | {pct(s['f1'])} | {pct(s['predictionCoverage'])} | {s['predictionsUnadjudicated']} |")
    lines.extend(["",f"Doğrulanmış yanlış fuzzy adayları **{total['confirmedFalseFuzzy']}**. Karara bağlanamayan fuzzy adayları **{total['unadjudicatedFuzzy']}**.",
                  "",
                  "## Ürün grubu ve tekrar çekimler","",
                  "Ürün düzeyinde her grup için manifest sırası ve referans kapsamına göre önceden seçilen tek temsilci fotoğraf kullanıldı. Temsilci metrikleri her mod için ayrı. Modlar ve tekrar çekimler ürün sayısını artırmaz. P035 ekmek bağlantısı ihtiyatlı gruplama olarak korundu.",
                  "",*table(dims["productRepresentativeByMode"]),"",
                  "| ProductID | Çekimler | Fotoğraf başına doğru bağlam (3 mod) | Temsilci |","|---|---|---|---|"])
    for group in payload["repeatedProducts"]:
        scores=", ".join(f"{i} {pct(dims['image'][i]['correctContext'])}" for i in group["images"])
        lines.append(f"| {group['productID']} | {', '.join(group['images'])} | {scores} | {group['referenceRepresentative']} |")
    lines.extend(["","## Önceki 90 koşuyla eşleştirilmiş karşılaştırma","",
                  "Bu tabloda eski raporun kapalı CSV referans tanımı aynen kullanıldı. Örneğin etiket dışı tahminleri yanlış sayma kuralı bu tabloyla sınırlı. Ana tablolar doğrulanamayan adayları ayırır.",
                  "", "| Koşu | Referans | Terim | Doğru bağlam | Contains + MayContain P / R / F1 |",
                  "|---|---:|---:|---:|---|"])
    for tag in ("prior","current"):
        r=legacy[tag]
        scores=" / ".join(pct(r["positive"][k]) for k in ("precision","recall","f1"))
        lines.append(f"| {'Faz 3 referansı' if tag=='prior' else 'Yeni eski-veri koşusu'} | {r.get('expected', 0)} | {r.get('captured', 0)} | {r.get('correct', 0)} | {scores} |")
    initial=legacy["initialBaseline"]
    lines.extend(["",f"14 Aralık ilk referansında terim {initial['captured']}/{initial['expected']}, doğru bağlam {initial['matchedContext']}/{initial['expected']}. Bu satır arşivden alındı.",
                  "",f"90 eşleştirilmiş koşuda birebir aynı ham OCR, normalize OCR ve tespit kanıtı sayıları sırasıyla {legacy['parity']['rawOCR']}, {legacy['parity']['normalizedOCR']} ve {legacy['parity']['detections']}. Normalize metin aynı olduğu halde değişen tespitler: {len(legacy['differentDetectionGivenIdenticalNormalized'])}.",
                  "", "## Negatif kontroller ve süre", ""])
    c=payload["negativeControls"]
    lines.extend([f"{len(c['images'])} geliştirme negatif kontrolü, {c['runs']} koşu. Contains veya mayContain çıkmayan koşu {c['runsWithoutContainsOrMayContain']}/{c['runs']}. Hiçbir kesin beyan çıkmayan koşu {c['runsWithoutAnyClaims']}/{c['runs']}. Belirsiz aday içeren koşu {c['runsWithUnresolved']}/{c['runs']}. Kontroller görünür panel kapsamıyla sınırlı.",
                  "", "| Süre | n | Medyan (sn) | p95 (sn) |","|---|---:|---:|---:|"])
    for k,t in total["timing"].items():
        vals=["N/A" if t[x] is None else f"{t[x]:.3f}" for x in ("medianSeconds","p95Seconds")]
        lines.append(f"| {k} | {t['n']} | {vals[0]} | {vals[1]} |")
    for mode, m in dims["mode"].items():
        t=m["timing"]["pipeline"]
        vals=["N/A" if t[x] is None else f"{t[x]:.3f}" for x in ("medianSeconds","p95Seconds")]
        lines.append(f"| {mode} · pipeline | {t['n']} | {vals[0]} | {vals[1]} |")
    lines.extend(["", "Toplam süre görüntü ön işleme ve Vision, ardından TextPrep ve tespiti kapsar. UI, dosya yükleme ve JSON yazma hariç. CER ve WER **N/A**. Etiket Text alanları birebir, tam OCR referansı değil.",
                  "", "## Manuel referans ve hata analizi", ""])
    review=payload["annotationReview"]
    sulf=payload["sulfiteCases"]
    lines.extend([f"V2 inceleme dosyasında ölçülen geliştirme fotoğraflarıyla ilişkili {review['development']} alan bulgusu var.",
                  "", "| İnceleme işareti | Tüm denetimde kayıt |", "|---|---:|",
                  *(f"| {k} | {n} |" for k,n in sorted(review["byStatus"].items())),
                  "", f"Toplam SO₂ koşulu ayrı izlenen {len({x['image'] for x in sulf})} geliştirme fotoğrafı ve {len(sulf)} koşu JSON’da kayıtlı. Bu sayıya referans, OCR kanıtı veya doğrulama notuyla işaretlenenler girer.",
                  "", "ID 52 Text önerisi kaynak kayda uygulanmadı.", "", "**Eski değer**", "",
                  payload["proposedTextCorrection"]["OldValue"], "", "**Önerilen değer**", "",
                  payload["proposedTextCorrection"]["ProposedValue"], "",
                  "Neden sıralaması, puanlanabilir başarısız referans atomlarından çıkarıldı. Aynı hata birden fazla gözlem taşıyabilir. Çok satırlı yapı, parantez ve dil geçişi tek başına nedensellik kanıtı değildir. OCR metninde dayanak terim bulunamaması, karakter bozulmasıyla tamamen okunmama arasında kesin ayrım sağlamaz.",
                  "", "| Neden veya doğrulama durumu | Gözlem |","|---|---:|"])
    for k,n in causes.most_common():lines.append(f"| {k} | {n} |")
    for k in taxonomy:
        if k not in causes:lines.append(f"| {k} | {'ayrı hariç tutulan atom ' + str(reasons[k]) if k in reasons else 'N/A — nedensellik doğrulanmadı'} |")
    diag=payload["diagnosticSummary"]
    lines.extend(["", f"Toplam {diag['fuzzyEvidence']} fuzzy kanıt var. Manuel Text tekrarında {diag['missesRecoveredOnManualText']} başarısız atom doğru sınıfa ulaştı. Bunların {diag['contextRecoveredOnManualText']} tanesinde OCR'da doğru terim zaten eşleşmişti. Bu fark terim dışında yüklem, noktalama ve satır kapsamının da incelenmesini gerektiriyor. Manuel tekrar kısmi Text’in etkisini ortadan kaldırmaz.",
                  "", "| Başarısız atomdaki yapısal gözlem | Sayı |", "|---|---:|",
                  *(f"| {k} | {n} |" for k,n in diag["descriptiveFlags"].items()),
                  "",
                  "- IMG_8522.JPG sarımsaklı mayonezde üç modda yumurta sarısı ve parantezli hardal terimi eşleşti, doğrudan bağlam kurulamadı. Yumurta, manuel Text tekrarında doğru sınıfa ulaştı.",
                  "- IMG_8530.JPG BBQ sosunun gri ve iyileştirilmiş koşularında yer fıstığı ve kaju için referans dayanakları OCR metninde bulunamadı. Bu kanıtlar manuel Text tekrarında geri geldi.",
                  "- IMG_8591.JPG için buğday lifi nedeniyle gelen gluten beyanı karara bağlanamadı. IMG_8563.JPG üzerindeki yoğurt/dondurma sözcükleri servis önerisinden gelen üç belirsiz aday üretti.",
                  "","Öncelik sırası tabloda doğrulanabilen sayımlara dayanır. İlk olarak doğru terimi okuyup sınıf üretemeyen bağlam örnekleri ve manuel tekrar ile geri gelen OCR kayıpları incelenebilir. Fuzzy eşik etkisi, yanlış okuma sırası ve görüntü kalitesini ayrı deney olmadan nedensel olarak puanlamadım.",
                  "", "JSON koşu düzeyinde ham ve normalize OCR, katalog kanıtı, referans, hata, süre ve kaynak sürümlerini içerir. Metrik CSV’sinde kırılımlar ve paydalar, hata CSV’sinde kayıt ve kanıt düzeyinde ayrıntı bulunur."])
    with path.open("x",encoding="utf-8") as f:
        f.write("\n".join(lines)+"\n")

if __name__=="__main__":
    main()
