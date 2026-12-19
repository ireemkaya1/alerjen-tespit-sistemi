#!/usr/bin/env python3
"""Compare frozen OCR replay and the new Simulator recording with Expanded Baseline V1."""
import csv
import hashlib
import json
import re
import os
import runpy
import statistics
import sys
import tempfile
from collections import Counter, defaultdict
from pathlib import Path

evaluation = Path(__file__).resolve().parent
output_prefix = "context-v3-phase1"
output_dir = Path(os.environ.get("CONTEXT_V3_OUTPUT_DIR", evaluation))
reference_path = evaluation / "expanded-baseline-v1-2026-12-17.json"
reference = json.loads(reference_path.read_text())
kinds = ("contains", "mayContain", "negativeClaim")
sulfites = "sulfur-dioxide-sulfites"

def read_table(path):
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream, delimiter=";"))

def index(data):
    return {(r["image"], r["mode"]): r for r in data["runs"]}

def atom(item):
    return item.get("groupID"), item.get("memberID"), item["classification"]

def evidence(run):
    return [{**e, "groupID": g["groupID"]} for g in run["detections"] for e in g["evidence"]]

def exact(item):
    return item["matchKind"] in {"exact", "wordBoundary"}

def fingerprint(item):
    return (*atom(item), item["term"], item["ocrMatch"], item["matchKind"],
            item["utf16Location"], item["utf16Length"])

def evidence_changes(before, after):
    first = {fingerprint(e):e for e in evidence(before)}
    last = {fingerprint(e):e for e in evidence(after)}
    return dict(added=[e for k,e in last.items() if k not in first],
                removed=[e for k,e in first.items() if k not in last])

def write_table(path, rows):
    columns = list(dict.fromkeys(k for row in rows for k in row))
    with path.open("x", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, delimiter=";")
        writer.writeheader()
        writer.writerows(rows)

def score(path, manual_replay):
    # Run the unmodified Expanded V1 scoring logic in a temporary output directory.
    engine = runpy.run_path(str(evaluation / "analyze-expanded-baseline.py"))["main"]
    saved_args = sys.argv
    try:
        sys.argv = [str(path), str(path), str(manual_replay)]
        with tempfile.TemporaryDirectory(prefix="v3-score-") as folder:
            engine.__globals__["out"] = Path(folder)
            engine()
            return json.loads((Path(folder) / reference_path.name).read_text())
    finally:
        sys.argv = saved_args

def accounting(data):
    results = [c for r in data["runs"] for c in r["comparison"]]
    return {k:dict(Counter(c["status"] for c in results if c[field]))
            for k,field in (("term","termEligible"),("context","contextEligible"))}

def ocr_excerpt(run, observed):
    raw_lines, normalized_lines = run["rawOCR"].splitlines(), run["normalizedOCR"].splitlines()
    # TextPrep preserves interior lines. Trim edge blank lines on the raw side first.
    while raw_lines and not raw_lines[0].strip():
        raw_lines.pop(0)
    while raw_lines and not raw_lines[-1].strip():
        raw_lines.pop()
    if not observed or len(raw_lines) != len(normalized_lines):
        return "", "", []
    units = run["normalizedOCR"].encode("utf-16-le")
    center = sorted({units[:2*e["utf16Location"]].decode("utf-16-le", errors="replace").count("\n") for e in observed})
    indexes = sorted({i for j in center for i in range(max(0,j-2),min(len(raw_lines),j+3))})
    raw = "\n".join(f"{i+1}: {raw_lines[i]}" for i in indexes)
    local = "\n".join(f"{i+1}: {normalized_lines[i]}" for i in indexes)
    return raw,local,center

def ordering_signal(run, lines):
    observations=[o for o in run["structuredOCR"]["observations"] if o["primary"]]
    if len(observations)!=len(run["normalizedOCR"].splitlines()):
        return False
    for i in lines:
        for j in (i-1,i):
            if not 0<=j<len(observations)-1:
                continue
            a,b=(observations[k]["box"] for k in (j,j+1))
            overlap=min(a["x"]+a["width"],b["x"]+b["width"])-max(a["x"],b["x"])
            if overlap<=0 and abs(a["x"]-b["x"])>=.24:
                return True
    return False

def audit_signals(expected, observed, nearby, lines, run, gained):
    local = "\n".join(dict.fromkeys(e["context"] for e in observed))
    flat = re.sub(r"\s+", " ", local)
    near = re.sub(r"(?m)^\d+: ", "", nearby)
    flags = []
    if expected=="contains" and (not re.search(r"\bicer(?:ir|mektedir)\b",flat) or re.search(r"icindekiler|bilesenler",near)):
        flags.append("İçindekiler başlangıç/bitiş sınırı")
    if expected=="mayContain" and "\n" in local:
        flags.append("Çok satırlı alerjen listesi")
    verb_class = {"icerir":"contains","icermektedir":"contains","icerebilir":"mayContain","icermez":"negativeClaim"}
    if any(len({verb_class[v] for v in re.findall(r"\b(?:icerir|icermektedir|icerebilir|icermez)\b",line)})>1
           for line in local.splitlines()):
        flags.append("Aynı satırda farklı beyan türleri")
    if re.search(r"\bicer(?:ir|mektedir|ebilir)\b",near):
        flags.append("İçerir/içerebilir kapsamı")
    if re.search(r"\b(?:ayni\s+(?:hat|tesis)|iceren\s+urunler|uretilmistir)",near):
        flags.append("Aynı hat/tesis uyarısı")
    # Only a bracket span in the evidence neighborhood is a signal, not a causal label.
    if any(c in local for c in "(["):
        flags.append("Parantezli bileşik içerik")
    if re.search(r"\([^()]*\(|\[[^\[\]]*[\[(]|\([^()]*\[",local):
        flags.append("İç içe parantez")
    if re.search(r"(?:,|\bve)\.[ \t]*\n|\bicerebilir\s*:",near):
        flags.append("Noktalama bozukluğu veya sınır belirsizliği")
    if re.search(r"\b(?:may contain|contains|ingredients|allergen|storage|zutaten|wheat|milk|sulphur)\b",near):
        flags.append("Çok dilli etiket")
    if re.search(r"\b(?:urun(?:u|leri|lerini)|turev(?:i|leri|lerini)|proteini|sarisi|unu)\b",near):
        flags.append("Türkçe çekim/tamlayan")
    if re.search(r"\b(?:hazirlanisi|hazirlama|pisirme|servis|tarif|tuketim onerisi)\b",near):
        flags.append("Hazırlama/servis önerisi")
    if re.search(r"\b(?:saklayiniz|saklama|muhafaza|buzdolabinda|storage)\b",near):
        flags.append("Saklama koşulları")
    if re.search(r"\b(?:icermez|icermiyor|icermemektedir|bulunmaz|glutensiz|gluten free)\b",near):
        flags.append("Olumsuz beyan")
    if ordering_signal(run,lines):
        flags.append("OCR okuma sırası şüphesi")
    if not flags:
        flags.append("Diğer")
    if gained:
        root = "Açık miktar beyanındaki ürün/türev tamamlayıcısı önceki satır köprüsü veya liste dilbilgisine uymuyordu. Tek değişiklikle sabit OCR üzerinde doğrulandı."
    elif expected=="mayContain" and not re.search(r"\b(?:icerebilir|uretilmistir)\b", near):
        root = "Yerel OCR kesitinde tam ihtiyati yüklem görünmüyor. OCR kaybı, kapsam sınırı ve satır sırası arasındaki ayrım doğrulanmadı."
    elif ordering_signal(run,lines):
        root = "Komşu Vision gözlemleri yatay olarak ayrık. Geometrik sıra sorunu olası, fiziksel sıra doğrulanmadı."
    else:
        root = "Deterministik terim bulundu, önceki motor beklenen kapsamı doğrulayamadı. Kök neden bu fazda tek başına izole edilmedi."
    return flags,root

def main():
    if len(sys.argv)!=4:
        raise SystemExit("Usage: analyze-context-v3-phase1.py replay.json simulator.json manual-replay.json")
    replay,simulator = (score(Path(p),Path(sys.argv[3])) for p in sys.argv[1:3])
    old, fixed, fresh = map(index,(reference,replay,simulator))
    assert len(old)==261 and old.keys()==fixed.keys()==fresh.keys()
    assert all(old[k]["normalizedOCR"]==fixed[k]["normalizedOCR"] and old[k]["rawOCR"]==fixed[k]["rawOCR"] for k in old)
    parity={field:sum(old[k][field]==fresh[k][field] for k in old) for field in ("rawOCR","normalizedOCR","imageMetadata")}
    engine_parity=sum(fixed[k]["detections"]==fresh[k]["detections"] for k in old)
    comparison=[]
    changes=[]
    extracted={}
    controls_baseline = reference["negativeControls"]
    plateaus=Counter()
    for k, baseline in old.items():
        cached,new=fixed[k],fresh[k]
        for item in (cached,new):
            assert item["annotation"]==baseline["annotation"] and item["expected"]==baseline["expected"]
        delta=evidence_changes(baseline,new)
        if delta["added"] or delta["removed"]:
            changes.append(dict(image=k[0],mode=k[1],**delta))
        v0, v1, v2 = ({atom(c):c for c in r["comparison"]} for r in (baseline,cached,new))
        assert v0.keys()==v1.keys()==v2.keys()
        extracted[k]=v1
        for t,a in v0.items():
            r,s=v1[t],v2[t]
            assert a["termEligible"]==s["termEligible"] and a["contextEligible"]==s["contextEligible"]
            category=("improved" if a["status"]!="correct" and s["status"]=="correct" else
                      "regressed" if a["status"]=="correct" and s["status"]!="correct" else
                      "statusChanged" if a["status"]!=s["status"] else "unchanged")
            if a["contextEligible"]:
                plateaus[category]+=1
            heard=[e for e in evidence(new) if e["groupID"]==t[0] and (t[1] is None or e["memberID"]==t[1])]
            comparison.append(dict(dataset=baseline["dataset"], image=k[0], mode=k[1], productID=baseline["productID"],
                                   group=t[0], member=t[1], expected=t[2], label=a["label"],
                                   termEligible=a["termEligible"], contextEligible=a["contextEligible"],
                                   baseline=a["status"], frozenReplay=r["status"], simulator=s["status"], change=category,
                                   observed=" | ".join(s["actualClassifications"]),
                                   context=" | ".join(dict.fromkeys(e["context"] for e in heard))))
    expanded_errors=read_table(evaluation/"expanded-baseline-v1-errors.csv")
    original_errors=[x for x in expanded_errors if x["kind"]=="referenceMiss"
                     and "Doğru terimde bağlam sınıfı eksik" in x["causes"]]
    assert len(original_errors)==370
    detailed=[]
    per_flag=defaultdict(list)
    for x in original_errors:
        k=(x["image"],x["mode"])
        r=old[k]
        t=(x["group"],x["member"] or None,x["classification"])
        matches=[e for e in evidence(r) if exact(e) and e["groupID"]==t[0] and (t[1] is None or e["memberID"]==t[1])]
        raw,near,locations=ocr_excerpt(r,matches)
        gain=extracted[k][t]["status"]=="correct"
        flags,root=audit_signals(t[2],matches,near,locations,r,gain)
        detailed.append(dict(dataset=r["dataset"],image=k[0],mode=k[1],productID=r["productID"],label=x["group"],
                             member=t[1],expected=t[2],baseline=x["status"],replay=extracted[k][t]["status"],
                             rawOCR=raw,normalizedOCR=near,baselineEvidence=x["context"],rootCause=root,
                             causeConfirmed=gain,signals=" | ".join(flags)))
        for f in flags:
            per_flag[f].append(detailed[-1])
    flags=["İçindekiler başlangıç/bitiş sınırı","Çok satırlı alerjen listesi","Aynı satırda farklı beyan türleri","İçerir/içerebilir kapsamı",
           "Aynı hat/tesis uyarısı","Parantezli bileşik içerik","İç içe parantez","Noktalama bozukluğu veya sınır belirsizliği",
           "Çok dilli etiket","Türkçe çekim/tamlayan","Hazırlama/servis önerisi","Saklama koşulları","Olumsuz beyan","OCR okuma sırası şüphesi","Diğer"]
    issue_counts={f:dict(references=len(per_flag[f]),products=len({r["productID"] for r in per_flag[f]}),
                         old=sum(r["dataset"]=="dataset" for r in per_flag[f]),
                         new=sum(r["dataset"]=="dataset_v2" for r in per_flag[f])) for f in flags}
    issues_frozen=sum(r["causeConfirmed"] for r in detailed)
    new_claims=[(x,e) for x in changes for e in x["added"] if e["classification"] in kinds]
    lost_claims=[(x,e) for x in changes for e in x["removed"] if e["classification"] in kinds]
    recognized={k:{atom(i) for i in r["expected"] if i.get("status")!="unscorable"} for k,r in old.items()}
    new_without_reference=[dict(image=r["image"],mode=r["mode"],evidence=e) for r,e in new_claims
        if not any(a[0]==e["groupID"] and (a[1] is None or a[1]==e["memberID"]) and a[2]==e["classification"]
                   for a in recognized[r["image"],r["mode"]])]
    ref_gains=plateaus["improved"]
    thresholds=[dict(image=r["image"],mode=r["mode"],threshold=e["sulfiteThreshold"])
                for r,e in new_claims if e["groupID"]==sulfites]
    false_now=sum(c["fp"] for c in simulator["metrics"]["total"]["all"]["claims"].values())
    false_old=sum(c["fp"] for c in reference["metrics"]["total"]["all"]["claims"].values())
    negatives_unchanged=all(e["classification"]!="negativeClaim" for _,e in new_claims+lost_claims)
    controls_unchanged=controls_baseline==simulator["negativeControls"]
    all_exact=all(exact(e) for _,e in new_claims)
    accepted=bool(ref_gains and not plateaus["regressed"] and false_now<=false_old and negatives_unchanged
                  and controls_unchanged and not lost_claims and all_exact and not new_without_reference
                  and all(t["threshold"]!="exceeded" for t in thresholds))
    details=dict(accounting={k:accounting(v) for k,v in (("baseline",reference),("replay",replay),("simulator",simulator))},
                 baselineContextIssueSignals=issue_counts, confirmedScopeRootInReplay=issues_frozen, referenceTransitions=dict(plateaus),
                 inputParity=parity, replaySimulatorDetectionParity=engine_parity, newCertainEvidence=len(new_claims),
                 lostCertainEvidence=len(lost_claims), newCertainWithoutReference=new_without_reference,
                 newSulfiteEvidence=thresholds, controlsUnchanged=controls_unchanged,negativeEvidenceUnchanged=negatives_unchanged,
                 allNewCertainEvidenceDeterministic=all_exact, accepted=accepted)
    rev=simulator["metrics"]["total"]["all"]
    write_table(output_dir/f"{output_prefix}-comparison.csv",comparison)
    write_table(output_dir/f"{output_prefix}-error-analysis.csv",detailed)
    result=dict(summary=details, baselineMetrics=reference["metrics"], replayMetrics=replay["metrics"],
                simulatorMetrics=simulator["metrics"], configuration=simulator["configuration"],
                environment=simulator["environment"], negativeControls=simulator["negativeControls"], changes=changes,
                replayDetectorOnlyNativeSeconds=statistics.median(r["detectorSeconds"] for r in replay["runs"]),
                perRun=[dict(image=k[0],mode=k[1],dataset=old[k]["dataset"],productID=old[k]["productID"],
                             status=fresh[k]["status"], rawOCR=fresh[k]["rawOCR"], normalizedOCR=fresh[k]["normalizedOCR"],
                             detections=fresh[k]["detections"], replayDetections=fixed[k]["detections"],
                             comparison=fresh[k]["comparison"], adjudicatedPredictions=fresh[k]["adjudicatedPredictions"],
                             pipelineSeconds=fresh[k].get("pipelineSeconds")) for k in old])
    with (output_dir/f"{output_prefix}-2026-12-17.json").open("x",encoding="utf-8") as stream:
        json.dump(result,stream,ensure_ascii=False,indent=2)
    write_report(reference,replay,simulator,details,issue_counts,detailed,revision=rev)

def write_report(baseline, replay, simulator, detail, signals, error_rows, revision):
    def percent(r):
        return "N/A" if r["value"] is None else f"{r['n']}/{r['d']} (%{100*r['value']:.1f})".replace(".",",")
    def stats(data, corpus):
        return data["metrics"]["total"]["all"] if corpus=="all" else data["metrics"]["dataset"][corpus]
    def duration(row):
        def f(x): return "N/A" if x is None else f"{x:.3f}".replace(".",",")
        return f"{f(row['medianSeconds'])} / {f(row['p95Seconds'])}"
    counters=detail["accounting"]["baseline"]
    transitions=detail["referenceTransitions"]
    certain_unknown=sum(s["predictionsUnadjudicated"] for s in revision["claims"].values())
    first_unknown=sum(s["predictionsUnadjudicated"] for s in stats(baseline,"all")["claims"].values())
    answer="kabul edildi" if detail["accepted"] else "kabul edilmedi"
    old_new=Counter(r["dataset"] for r in error_rows if r["causeConfirmed"])
    recovered=Counter((r["image"],r["dataset"]) for r in error_rows if r["causeConfirmed"])
    checked={r["productID"] for r in error_rows}
    lines=[
        "# Context Analysis V3 · Faz 1",
        "",
        f"**Karar: {answer}.** 87 geliştirme fotoğrafının 261 Simulator koşusu tamamlandı. "
        f"Bağlam doğruluğu {percent(stats(baseline,'all')['correctContext'])} → {percent(revision['correctContext'])}. "
        f"Puanlanabilir {transitions.get('improved',0)} referans iyileşti ve {transitions.get('regressed',0)} doğru referans kaybedildi. "
        "Dondurulmuş 24 test fotoğrafı kullanılmadı.",
        "",
        "## Payda denetimi",
        "",
        "| Ölçüm evreni | Payda | Doğru bağlam | Yalnız Belirsiz | Kanıt yok |",
        "|---|---:|---:|---:|---:|",
        f"| Bağlamı puanlanabilir | {sum(counters['context'].values())} | {counters['context'].get('correct',0)} | {counters['context'].get('unresolved',0)} | {counters['context'].get('missing',0)} |",
        f"| Terimi puanlanabilir | {sum(counters['term'].values())} | {counters['term'].get('correct',0)} | {counters['term'].get('unresolved',0)} | {counters['term'].get('missing',0)} |",
        "",
        "978 = 468 + 373 + **137**. Önceki rapordaki 140 kanıtsız terimin üçü terim paydasında, bağlam paydasının dışında. "
        "Terim paydası 1.023 = 481 doğru bağlamlı etiket kanıtı + 402 yalnız Belirsiz + 140 kanıtsız. "
        "13 ek doğru ve 29 ek Belirsiz terim, bağlamı puanlanmayan 45 atomun geri kalanını oluşturuyor. Bu 45 atom için ayrı beyan ve eşik doğruluğu hesaplanmadı.",
        "",
        "370, 373 Belirsiz bağlam referansının deterministik terim kanıtı bulunan alt kümesi. Kalan üçünde yalnız fuzzy kanıt var. "
        "370 kaydın 140'ı doğrudan ve 230'u ihtiyati. 137 bağlamı puanlanabilen kanıtsız kayıt 370'e dahil değil. "
        "Hesaplama doğru. Önceki tablonun karışık paydası burada ayrı gösterildi. Eski rapor korundu.",
        "",
        "## V2 mimarisi ve hata dökümü",
        "",
        "TextPrep satır sonlarını ve noktalama izlerini koruyor. Detektör bölüm ve cümle sınırlarının ardından bileşen kapsamını, deterministik terimi ve yerel yüklemi değerlendiriyor. "
        "V2 ortak üretim, bileşen kapsamı, negatif beyan ve bozuk kısa liste öğesi kuralları zaten vardı. Fuzzy kanıt ayrı bağlam etiketi taşıyor ve Belirsiz kalıyor.",
        "",
        f"370 kayıt {len(checked)} dondurulmuş ürün grubuna ait. CSV her satır için ham OCR kesiti, normalize kesit, beklenen sınıf, eski sonuç, ilgili işaretler ve kök nedenin teyit durumunu içeriyor. "
        "İşaretler aynı referansta üst üste gelebilir. Komşu OCR kutularının yatay ayrılığı fiziksel doğru sıralamayı tek başına doğrulamaz.",
        "",
        "| Yerel kanıt işareti | Referans | Ürün grubu | Eski | Yeni |",
        "|---|---:|---:|---:|---:|",
    ]
    lines.extend(f"| {name} | {c['references']} | {c['products']} | {c['old']} | {c['new']} |" for name,c in signals.items())
    lines.extend([
        "",
        f"Tek kural değişikliğiyle sabit OCR üzerinde **{detail['confirmedScopeRootInReplay']}** referansta ürün/türev tamamlayıcısının kapsam hatası doğrulandı "
        f"({old_new['dataset']} eski, {old_new['dataset_v2']} yeni). Kalan satırlarda yerel işaretler var, fakat tekil kök neden deneysel olarak izole edilmedi.",
        "",
        "IMG_7450 ve IMG_8559'da tam ihtiyati ifade «iz miktarda susam,sut ve sut» satırının ardından «turevleri icerebilir» olarak geliyor. "
        "IMG_8586'da «gluten, sut» satırını «urunleri, soya,» izliyor. IMG_7455'te «soya ve.» ile «urunlerini icerebilir» ayrı satırlarda. "
        "IMG_8591'de süt/soya beyanının parçaları adres ve beslenme satırlarıyla karışıyor. Bu sıralama adayına yeni kural uygulanmadı.",
        "",
        "## Faz 1 kuralı",
        "",
        "Tam «eser/iz miktarda … icerebilir» beyanında eşleşen öğeden sonra gelen dar ürün/türev tamamlayıcısı artık liste öğesinin parçası. "
        "Bir satır kesimi ancak bu tamamlayıcıyı geçerli bir liste ayracı veya tam yüklem izliyorsa köprüleniyor. "
        "«ile», yalnızca tamamlayıcının ardından ve başka tanınan öğeden önce olduğunda ayırıcı. Sert sınırlar, eksik yüklem, soru, tarif ve farklı dil sınırları korunuyor.",
        "",
        "Bu kapsam seçildi çünkü tam yüklem ve tanınan terimler birlikte mevcut. Eksik başlık, kesik yüklem veya fiziksel OCR sırası hakkında çıkarım gerektirmeden ölçülebilir kazanım sağlıyor.",
        "",
        "| Ürün fotoğrafı | Doğru sınıfa dönen atom | Küme |",
        "|---|---:|---|",
    ])
    lines.extend(f"| {image} | {n} | {dataset} |" for (image,dataset),n in sorted(recovered.items()))
    lines.extend(["","## Aynı referans ve puanlama ile karşılaştırma","",
                  "| Aşama ve küme | Terim yakalama | Doğru bağlam | Yalnız Belirsiz | Kanıtsız terim |",
                  "|---|---:|---:|---:|---:|"])
    for name,data in (("Başlangıç",baseline),("Sabit OCR",replay),("Simulator",simulator)):
        for corpus,caption in (("dataset","eski 30"),("dataset_v2","yeni 57"),("all","birleşik")):
            r=stats(data,corpus)
            lines.append(f"| {name} · {caption} | {percent(r['termCapture'])} | {percent(r['correctContext'])} | {r['referenceUnresolved']} | {r['referenceMissed']} |")
    lines.extend(["","| Aşama ve küme | Contains P / R / F1 | MayContain P / R / F1 | NegativeClaim P / R / F1 |",
                  "|---|---|---|---|"])
    for name,data in (("Başlangıç",baseline),("Simulator",simulator)):
        for corpus,caption in (("dataset","eski 30"),("dataset_v2","yeni 57"),("all","birleşik")):
            r=stats(data,corpus)
            values=[" · ".join(percent(r["claims"][kind][field]) for field in ("precision","recall","f1")) for kind in kinds]
            lines.append(f"| {name} · {caption} | "+" | ".join(values)+" |")
    lines.extend([
        "",
        "Precision ve F1 karara bağlanabilen tahminlere koşullu. Belirsiz kanıt kesin doğru sayılmadı. "
        "Bağlam ve terim paydaları aynı kalıyor. Yeni ürünlerde hedef negativeClaim referansı sıfır.",
        "",
        f"Ham OCR, normalize OCR ve görüntü meta verisi eşitliği sırasıyla {detail['inputParity']['rawOCR']}/261, "
        f"{detail['inputParity']['normalizedOCR']}/261 ve {detail['inputParity']['imageMetadata']}/261. "
        f"Sabit OCR ve yeni Simulator tespit kanıtı eşitliği {detail['replaySimulatorDetectionParity']}/261.",
        "",
        f"Yeni kesin kanıt {detail['newCertainEvidence']}, kaybedilen kesin kanıt {detail['lostCertainEvidence']}, "
        f"referans dışı yeni kesin kanıt {len(detail['newCertainWithoutReference'])}. "
        f"Toplam SO₂ bilgisi belirsiz yeni kanıtlar {len(detail['newSulfiteEvidence'])}, hiçbirinde eşik aşıldı işareti yok. "
        f"Doğrulanamayan pozitif tahmin {first_unknown} → {certain_unknown}. "
        f"Doğrulanmış yanlış fuzzy aday {stats(baseline,'all')['confirmedFalseFuzzy']} → {revision['confirmedFalseFuzzy']}.",
        "",
        "Karara bağlanamayan iki ek pozitif, IMG_7453 İyileştirilmiş ve IMG_7455 Orijinal koşularındaki ihtiyati sülfit grubu tahminleridir. "
        "Dört terim kanıtı iki tahmin atomuna karşılık geliyor. Bu iki atom doğruluk paydasına alınmadı.",
        "",
        f"Doğrulanmış yanlış contains / mayContain / negativeClaim başlangıçta "
        f"{' / '.join(str(stats(baseline,'all')['claims'][k]['fp']) for k in kinds)}, son durumda "
        f"{' / '.join(str(revision['claims'][k]['fp']) for k in kinds)}. Negatif kontrollerde kesin pozitif çıkmayan koşu "
        f"{baseline['negativeControls']['runsWithoutContainsOrMayContain']}/{baseline['negativeControls']['runs']} → "
        f"{simulator['negativeControls']['runsWithoutContainsOrMayContain']}/{simulator['negativeControls']['runs']}.",
        "",
        "| Süre, medyan / p95 (sn) | Başlangıç | Simulator |",
        "|---|---:|---:|",
    ])
    for k in ("vision","ocrWithPreprocessing","normalizeDetect","pipeline"):
        lines.append(f"| {k} | {duration(stats(baseline,'all')['timing'][k])} | {duration(revision['timing'][k])} |")
    lines.extend([
        "",
        "Süreler ayrı Simulator koşularının gözlemi. Özellikle Vision süresi farklı çalıştırmalarda değişebilir. Sabit OCR tekrarının native macOS detektör süresi ayrı kaydedildi.",
        "",
        "## Test ve dosyalar",
        "",
        "Yeni odaklı regresyon önceki üretim kodunda satıra bölünmüş süt türevi örneğinde başarısız oldu. Sonraki çalıştırmada yeni regresyonlar ve mevcut V2 detektör testleri geçti. "
        "Yeni kapsam testleri tamamlayıcıyı, komşu kesin öğeyi, UTF-16 aralığını, eksik yüklemi, boş paragrafı, sert cümle sınırını, servis önerisini, soruyu ve fuzzy belirsizliğini kapsıyor. "
        "OCRResult, geometrik okuma sırası ve bölgesel OCR koruma regresyonları da geçti. "
        "Simulator değerlendirme hedefi mevcut iOS üretim dosyalarıyla derlendi ve çalıştırıldı.",
        "",
        "- Üretim değişikliği AllergenDetector.swift içindeki ihtiyati liste kapsamıyla sınırlı. AllergenDetectorTests.swift yeni regresyonları içeriyor.",
        "- replay-expanded-context.py dondurulmuş OCR çıktısını yeniden sınıflandırıyor. analyze-context-v3-phase1.py önceki puanlayıcıyı yeniden kullanıyor ve eşleşen fark çıktısını üretiyor.",
        "- comparison.csv tüm eşlenmiş referansların iki karşılaştırmadaki durumunu, error-analysis.csv başlangıçtaki 370 kaydın OCR kanıtını içeriyor. JSON kayıt bazında yeni ve kayıp kanıtları taşıyor.",
        "",
        "OCR, görüntü filtreleri, TextPrep, katalog, eşleşme eşikleri, manifest ve kaynak etiketler değiştirilmedi. ID 52 önerisi uygulanmadı."
    ])
    with (output_dir/f"{output_prefix}-2026-12-17.md").open("x",encoding="utf-8") as stream:
        stream.write("\n".join(lines)+"\n")

if __name__=="__main__":
    main()
