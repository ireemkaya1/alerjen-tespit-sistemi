import Foundation

let data = try Data(contentsOf: URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json"))
let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: data)
try AllergenStore.validate(catalog)
let detector = try AllergenDetector(catalog: catalog)

func inspect(_ text: String) -> [AllergenDetection] {
    detector.detect(in: TextPrep.normalize(text))
}

func evidence(_ results: [AllergenDetection], _ group: String?) -> [AllergenEvidence] {
    results.first(where: { $0.groupID == group })?.evidence ?? []
}

func expect(_ outcome: Bool, _ message: String) {
    guard outcome else {
        FileHandle.standardError.write(Data("FAIL: \(message)\n".utf8))
        exit(1)
    }
}

let ingredients = inspect("icindekiler: bugday unu (gluten icerir), sut tozu.")
expect(evidence(ingredients, "gluten-cereals").contains { $0.classification == .contains }, "A: gluten")
expect(evidence(ingredients, "milk").map(\.term) == ["sut tozu"], "A: longest milk match")
expect(evidence(ingredients, "milk").first?.classification == .contains, "A: milk powder")

let nuts = evidence(inspect("alerjen uyarisi: eser miktarda findik ve badem icerebilir."), "tree-nuts")
expect(Set(nuts.compactMap(\.memberID)) == ["hazelnut", "almond"], "B: both nut members")
expect(nuts.allSatisfy { $0.classification == .mayContain }, "B: precaution")
let commas = evidence(inspect("iz miktarda findik, badem, susam icerebilir."), "tree-nuts")
expect(commas.count == 2 && commas.allSatisfy { $0.classification == .mayContain }, "comma-separated list")

let negative = evidence(inspect("alerjen uyarisi: gluten icermez."), "gluten-cereals")
expect(negative.map(\.classification) == [.negativeClaim], "C: only negative evidence")
expect(evidence(inspect("gluten icerir"), "gluten-cereals").map(\.classification) == [.contains],
       "explicit contains")
let mixed = inspect("sut icermektedir ancak gluten icermez.")
expect(evidence(mixed, "milk").map(\.classification) == [.contains] &&
       evidence(mixed, "gluten-cereals").map(\.classification) == [.negativeClaim], "mixed statement scope")
expect(evidence(inspect("iz miktarda susam icerebilir"), "sesame").map(\.classification) == [.mayContain],
       "iz miktarda")
expect(evidence(inspect("glutensiz"), "gluten-cereals").map(\.classification) == [.negativeClaim], "explicit gluten-free")
expect(evidence(inspect("glutensiz urunlerle saklayiniz"), "gluten-cereals").map(\.classification) == [.unresolved],
       "gluten-free wording about another product")

let mentions = evidence(inspect("gluten intoleransi olan bireyler icin uygundur. ambalaj acildiktan sonra gluten iceren urunlerle ayni ortamda muhafaza etmeyiniz."), "gluten-cereals")
expect(mentions.count == 2 && mentions.allSatisfy { $0.classification == .unresolved }, "D: contextual mentions")
expect(evidence(inspect("icindekiler: misir irmigi."), "gluten-cereals").isEmpty, "E: corn semolina")
expect(evidence(inspect("icindekiler: hindistan cevizi."), "tree-nuts").isEmpty, "F: coconut")

let soy = inspect("icindekiler: soya sutu.")
expect(evidence(soy, "soybeans").map(\.term) == ["soya sutu"], "G: soy milk phrase")
expect(evidence(soy, "milk").isEmpty, "G: no dairy")

let pistachio = inspect("eser miktarda antep fistigi icerebilir.")
expect(evidence(pistachio, "tree-nuts").first?.memberID == "pistachio", "H: pistachio group and member")
expect(evidence(pistachio, "tree-nuts").first?.classification == .mayContain, "H: precaution")
expect(evidence(pistachio, "peanuts").isEmpty, "H: no peanut")

let sulfites = evidence(inspect("sodyum metabisulfit (e223)"), "sulfur-dioxide-sulfites")
expect(Set(sulfites.map(\.term)) == ["sodyum metabisulfit", "e223"], "I: both sulfite mentions")
expect(sulfites.allSatisfy { $0.sulfiteThreshold == .unresolved && $0.classification == .unresolved },
       "I: unknown total SO2")
for (amount, threshold): (String, SulfiteThreshold) in [("10", .atOrBelow), ("10,1", .exceeded)] {
    let measured = evidence(inspect("e-223, tuketime hazir urunde toplam so2: \(amount) mg/kg."), "sulfur-dioxide-sulfites")
    expect(measured.first?.sulfiteThreshold == threshold, "strict threshold at \(amount)")
}
let missingBasis = evidence(inspect("e 223, toplam so2: 15 mg/l."), "sulfur-dioxide-sulfites")
expect(missingBasis.first?.sulfiteThreshold == .unresolved, "measurement basis required")

let conflicting = evidence(inspect("icindekiler: sut tozu, sut tozu. alerjen uyarisi: sut icermez."), "milk")
expect(conflicting.count == 2 && Set(conflicting.map(\.classification)) == [.contains, .negativeClaim],
       "retain conflicting statements and deduplicate repeated terms")
let qualified = inspect("icindekiler: badem sut, vegan peynir, yer fistigi ezmesi.")
expect(evidence(qualified, "milk").allSatisfy { $0.classification != .contains }, "qualified dairy-like phrases")
expect(evidence(qualified, "peanuts").map(\.term) == ["yer fistigi ezmesi"], "longest peanut phrase")
expect(evidence(inspect("icindekiler: fistik"), nil).map(\.classification) == [.unresolved], "bare ambiguous nut")
expect(evidence(inspect("icindekiler: su, besin degerleri: sut"), "milk").map(\.classification) == [.unresolved],
       "stop at nutrition heading")
expect(evidence(inspect("icindekiler: su,\ningredients: milk"), "milk").map(\.classification) == [.unresolved],
       "stop at English heading")
expect(evidence(inspect("icindekiler:\nsu,\nsut tozu."), "milk").map(\.classification) == [.contains],
       "wrapped ingredient list")
expect(evidence(inspect("icindekiler: bugday glukoz surubu."), "gluten-cereals").map(\.classification) == [.unresolved],
       "possible labeling exception")
expect(evidence(inspect("icindekiler: sut icermeyen cikolata."), "milk").map(\.classification) == [.unresolved],
       "do not infer dairy from an unsupported negative formulation")
expect(evidence(inspect("icindekiler: findik (icerebilir)."), "tree-nuts").map(\.classification) == [.mayContain],
       "parenthetical predicate governs preceding term")
expect(evidence(inspect("gluten icerir, eger bugday unu eklenirse."), "gluten-cereals")
    .allSatisfy { $0.classification == .unresolved }, "conditional wording")
let rangeText = "🍽 alerjen uyarisi: eser miktarda susam icerebilir."
let sesame = evidence(inspect(rangeText), "sesame")
expect(sesame.first?.classification == .mayContain, "trace claim")
expect(sesame.first.map { (rangeText as NSString).substring(with: $0.range) } == "susam", "UTF-16 range")
expect(inspect("seker, sutlac, findikli").isEmpty, "whole-word boundaries")

let warningMembers: Set<String> = ["pistachio", "almond", "hazelnut", "walnut", "cashew"]
for warning in [
    "eser miktarda antep fistigi, badem, findik, ceviz, kaju fistigi icerebilir.",
    "eser miktarda antep fistigi, badem,\nfindik, ceviz, kaju fistigi icerebilir.",
    "eser miktarda antep fistigi, badem,\nfindik, ceviz\nve kaju fistigi icerebilir."
] {
    let items = evidence(inspect(warning), "tree-nuts")
    expect(Set(items.compactMap(\.memberID)) == warningMembers &&
           items.allSatisfy { $0.classification == .mayContain }, "coordinated warning A")
    expect(items.allSatisfy { (warning as NSString).substring(with: $0.range) == $0.term },
           "coordinated warning preserves original ranges")
}

let peanut = inspect("icindekiler: kavrulmus yer fistigi, tuz.\nyer fistigi").first
expect(peanut?.groupID == "peanuts" && peanut?.primaryClassification == .contains &&
       peanut?.summary == "İçeriyor", "peanut summary B")
expect(peanut.map { Set($0.evidence.map(\.classification)) } == [.contains, .unresolved],
       "peanut summary B preserves both details")

let threeNuts = evidence(inspect("eser miktarda badem, findik ve ceviz icerebilir."), "tree-nuts")
expect(threeNuts.count == 3 && threeNuts.allSatisfy { $0.classification == .mayContain },
       "coordinated warning C")

for sample in [
    "badem. urunu serin yerde saklayiniz. findik icerebilir.",
    "badem\n\nfindik icerebilir.",
    "badem,\n\nfindik icerebilir.",
    "badem,\nbesin degerleri: findik icerebilir.",
    "badem,\nsaklama kosullari: findik icerebilir.",
    "badem,\nuretici firma: findik icerebilir."
] {
    let items = evidence(inspect(sample), "tree-nuts")
    expect(items.first(where: { $0.memberID == "almond" })?.classification == .unresolved &&
           items.first(where: { $0.memberID == "hazelnut" })?.classification == .mayContain,
           "statement boundary D: \(sample)")
}

let contradiction = inspect("icindekiler: sut tozu. sut icermez.").first
expect(contradiction?.summary == "İçeriyor · Çelişkili beyan" &&
       contradiction?.evidence.count == 2, "contradiction remains visible")
let differentMembers = inspect("icindekiler: badem. findik icermez.").first
expect(differentMembers?.hasConflictingEvidence == false, "different nut members are not contradictory")

for claim in [
    "alarjen uyarisi:gluten icermez.",
    "alarjen uyarisi: gluten icermez.",
    "alerjen uyarisi:gluten icermez.",
    "alerjen uyarisi: gluten icermez.",
    "uyari - gluten icermez.",
    "glutensiz.",
    "glutensizdir",
    "gluten free",
    "bu urun glutensiz",
    "this product is gluten free."
] {
    let groups = inspect(claim)
    expect(groups.map(\.groupID) == ["gluten-cereals"] &&
           groups.first?.evidence.map(\.classification) == [.negativeClaim] &&
           groups.first?.summary == "İçermediği beyan ediliyor", "gluten negative claim: \(claim)")
}

for claim in ["glutensiz fabrika", "gluten free factory"] {
    expect(evidence(inspect(claim), "gluten-cereals").map(\.classification) == [.unresolved],
           "ambiguous gluten claim: \(claim)")
}

for (claim, group) in [
    ("sut icermez", "milk"),
    ("sut icermiyor", "milk"),
    ("yer fistigi icermemektedir", "peanuts")
] {
    expect(evidence(inspect(claim), group).map(\.classification) == [.negativeClaim],
           "negative predicate: \(claim)")
}

let glutenConflict = inspect("icindekiler: bugday unu (gluten icerir). gluten icermez.").first
expect(glutenConflict?.groupID == "gluten-cereals" &&
       glutenConflict.map { Set($0.evidence.map(\.classification)) } == [.contains, .negativeClaim] &&
       glutenConflict?.summary == "İçeriyor · Çelişkili beyan", "opposing gluten declarations")

let storage = inspect("ambalaj acildiktan sonra gluten iceren urunlerle ayni ortamda muhafaza etmeyiniz.")
expect(evidence(storage, "gluten-cereals").map(\.classification) == [.unresolved],
       "storage mention does not assert gluten")

for predicate in ["icerir", "icermektedir"] {
    let items = inspect("yumurta, badem ve findik \(predicate).").flatMap(\.evidence)
    expect(Set(items.map(\.term)) == ["yumurta", "badem", "findik"] &&
           items.allSatisfy { $0.classification == .contains }, "Biscotti A: positive list with \(predicate)")
}

for label in [
    "yumurta, badem ve kukurt dioksit icerir, iz miktarda susam ve findik icerebilir.",
    "yumurta,\nbadem ve kukurt dioksit icerir,\niz miktarda susam ve\nfindik icerebilir.",
    "icindekiler: yumurta,\nbadem ve kukurt dioksit icerir,\niz miktarda susam ve findik icerebilir."
] {
    let items = inspect(label).flatMap(\.evidence)
    let positive: Set<String> = ["yumurta", "badem", "kukurt dioksit"]
    let precaution: Set<String> = ["susam", "findik"]
    expect(Set(items.filter { $0.classification == .contains }.map(\.term)) == positive &&
           Set(items.filter { $0.classification == .mayContain }.map(\.term)) == precaution,
           "Biscotti B/C: positive and precautionary scopes")
    expect(items.first(where: { $0.term == "kukurt dioksit" })?.sulfiteThreshold == .unresolved,
           "Biscotti B/C: sulfite presence claim does not establish its threshold")
    expect(items.allSatisfy { (label as NSString).substring(with: $0.range) == $0.term },
           "Biscotti B/C: preserve evidence ranges")
}

for label in [
    "yumurta, badem ve kukurt doksit icerir, iz miktarda stisam, f ... findik ...",
    "yumurta, badem ve\nkukurt doksit icermektedir, iz miktarda stisam, findik icerebilir.",
    "yumurta, badem ve kukurt doksit icerir, iz miktarda stisam icerebilir."
] {
    let items = inspect(label).flatMap(\.evidence)
    expect(Set(items.filter { $0.classification == .contains }.map(\.term)) == ["yumurta", "badem"],
           "Biscotti OCR: exact positives survive an unreadable final item")
    expect(Set(items.filter { $0.matchKind == .exact }.map(\.term)).isSubset(of: ["yumurta", "badem", "findik"]) &&
           items.filter { $0.term == "findik" }.allSatisfy { $0.classification == .unresolved },
           "Biscotti OCR: corrupted terms never match exactly and unclear precaution stays unresolved")
}

let recoveredWarning = inspect("yumurta, badem ve kukurt doksit icerir, iz miktarda findik icerebilir.")
expect(evidence(recoveredWarning, "tree-nuts").first(where: { $0.term == "findik" })?.classification == .mayContain,
       "Biscotti OCR: independently readable precaution")

for label in [
    "gluten intoleransi olan bireyler icin uygundur.",
    "ambalaj acildiktan sonra gluten iceren urunlerle ayni ortamda muhafaza etmeyiniz.",
    "badem ve yumurta aromali biscotti",
    "yumurta, badem ve ambalaj bilgisi icerir."
] {
    let items = inspect(label).flatMap(\.evidence)
    expect(!items.isEmpty && items.allSatisfy { $0.classification == .unresolved },
           "Biscotti D/E and ambiguous context: \(label)")
}

for (text, group, term, observed, distance, context): (String, String, String, String, Int, AllergenClassification) in [
    ("iz miktarda stisam icerebilir.", "sesame", "susam", "stisam", 2, .mayContain),
    ("kukurt doksit icerir.", "sulfur-dioxide-sulfites", "kukurt dioksit", "kukurt doksit", 1, .contains),
    ("icindekiler: yer fistig, tuz.", "peanuts", "yer fistigi", "yer fistig", 1, .contains),
    ("yer fistig icermez.", "peanuts", "yer fistigi", "yer fistig", 1, .negativeClaim)
] {
    let items = evidence(inspect(text), group)
    expect(items.count == 1 && items.first?.term == term &&
           items.first?.matchedText == observed && items.first?.matchKind == .fuzzy(distance: distance) &&
           items.first?.classification == .unresolved && items.first?.contextClassification == context,
           "fuzzy evidence and uncertainty: \(text)")
    expect(items.first.map { (text as NSString).substring(with: $0.range) } == observed,
           "fuzzy source range: \(text)")
}

for text in ["icindekiler: sun, soy, e225.", "icindekiler: fistik, fistig.", "icindekiler: misir irmigi.",
             "icindekiler: hindistan cevizi.", "yer, fistig icerir.", "yer fistig aromali biskuvi",
             "stisam. urunu serin yerde saklayiniz.", "icindekiler: yulaf sutu.",
             "gluten intoleransi olan bireyler icin uygundur.", "icindekiler: sistem, aroma.",
             "kururt doksit icerir.", "icindekiler: yer fistigxx."] {
    expect(inspect(text).flatMap(\.evidence).allSatisfy { $0.matchKind == .exact },
           "exclude ambiguous or out-of-context approximate matches: \(text)")
}

let fuzzyBiscotti = inspect("yumurta, badem ve kukurt doksit icerir, iz miktarda stisam icerebilir.")
expect(evidence(fuzzyBiscotti, "eggs").first?.classification == .contains &&
       evidence(fuzzyBiscotti, "tree-nuts").first?.classification == .contains &&
       evidence(fuzzyBiscotti, "sesame").first?.contextClassification == .mayContain &&
       evidence(fuzzyBiscotti, "sulfur-dioxide-sulfites").first?.sulfiteThreshold == .unresolved,
       "fuzzy candidates preserve independent Biscotti scopes and sulfite threshold")

let sameList = evidence(inspect("icindekiler: yer fistig, yer fistigi."), "peanuts")
expect(sameList.count == 1 && sameList.first?.matchKind == .exact &&
       sameList.first?.classification == .contains, "no duplicate evidence inside one ingredient list")

for text in ["yer fistig icerir. yer fistigi icermez.", "yer fistigi icermez. yer fistig icerir."] {
    let groups = inspect(text)
    let items = evidence(groups, "peanuts")
    expect(groups.count == 1 && items.count == 2 && items.first?.matchKind == .exact &&
           items.first?.classification == .negativeClaim, "exact negative evidence retains priority")
    expect(items.last?.matchKind == .fuzzy(distance: 1) &&
           items.last?.classification == .unresolved && items.last?.contextClassification == .contains &&
           groups.first?.primaryClassification == .negativeClaim &&
           groups.first?.summary == "İçermediği beyan ediliyor · Çelişkili beyan",
           "opposing fuzzy evidence is retained in either order without a definite positive")
}

for text in ["stisam, findk icerebilir.", "stisam ve findk icerebilir."] {
    let items = inspect(text).flatMap(\.evidence)
    expect(items.count == 2 && Set(items.map(\.term)) == ["susam", "findik"] &&
           items.allSatisfy { $0.classification == .unresolved && $0.contextClassification == .mayContain },
           "joint fuzzy precaution: \(text)")
    expect(items.allSatisfy { (text as NSString).substring(with: $0.range) == $0.matchedText },
           "joint fuzzy evidence retains original spans")
}

for text in ["stisam. findk icerebilir.", "stisam; findk icerebilir."] {
    let items = inspect(text).flatMap(\.evidence)
    expect(items.map(\.term) == ["findik"] && items.first?.contextClassification == .mayContain,
           "joint fuzzy context stops at sentence or clause boundaries")
}

expect(inspect("stisam, findk ...").isEmpty, "truncated precaution does not yield a classification")
expect(inspect("stisam, findk ve okunamayan icerebilir.").isEmpty,
       "unrecognized list item prevents assigning precautionary context")

let exactConflict = inspect("yer fistigi icerir. yer fistigi icermez.").first
expect(exactConflict?.evidence.count == 2 && exactConflict?.evidence.allSatisfy { $0.matchKind == .exact } == true &&
       exactConflict?.primaryClassification == .contains && exactConflict?.hasConflictingEvidence == true,
       "opposing exact claims retain both records")

let inverseConflict = inspect("yer fistigi icerir. yer fistig icermez.").first
expect(inverseConflict?.evidence.count == 2 && inverseConflict?.primaryClassification == .contains &&
       inverseConflict?.hasConflictingEvidence == true &&
       inverseConflict?.evidence.last?.contextClassification == .negativeClaim,
       "exact positive preserves the opposing approximate negative claim")

let duplicateClaim = evidence(inspect("yer fistigi icerir. yer fistig icerir."), "peanuts")
expect(duplicateClaim.count == 1 && duplicateClaim.first?.matchKind == .exact,
       "exact evidence still subsumes the same approximate claim")

let precautionaryCases: [(String, Set<String>)] = [
    ("eser miktarda sut urunu ve soya urunu icerebilir.", ["sut", "soya"]),
    ("iz miktarda\nfindik ve badem\nicerebilir.", ["findik", "badem"]),
    ("susam ve findik icerebilir.", ["susam", "findik"]),
    ("eser miktarda susam, antep\nfistigi ve soya urunu icerebilir.", ["susam", "antep fistigi", "soya"]),
    ("bu urun gluten, kaju, kereviz, soya,\nhardal ve susam iceren urunlerle ayni hatta uretilmistir.",
     ["gluten", "kaju", "kereviz", "soya", "hardal", "susam"]),
    ("findik ve sut urunu iceren urunlerle\nayni tesiste uretilmistir.", ["findik", "sut"]),
    ("yumurta icerir eser miktarda susam ve findik icerebilir.", ["susam", "findik"]),
    ("eser miktarda sut urunu ve susam icerebilir.-", ["sut", "susam"])
]
for (text, terms) in precautionaryCases {
    let items = inspect(text).flatMap(\.evidence)
    expect(Set(items.filter { $0.classification == .mayContain }.map(\.term)) == terms,
           "V2 precaution scope: \(text)")
    expect(items.allSatisfy { (text as NSString).substring(with: $0.range) == $0.matchedText },
           "V2 source spans: \(text)")
    expect(items.filter { terms.contains($0.term) }.allSatisfy { $0.classification != .contains },
           "V2 shared production is not a direct ingredient")
}
expect(evidence(inspect("yumurta icerir eser miktarda findik"), "eggs").first?.classification == .contains,
       "V2 punctuation loss still leaves a complete direct declaration")
let bilingualBoundary = inspect("eser miktarda susam,\nIngredients: findik icerebilir.")
expect(evidence(bilingualBoundary, "sesame").first?.classification == .unresolved,
       "V2 do not carry precaution across English ingredients heading")
let paragraphBoundary = inspect("iz miktarda susam,\n\nfindik icerebilir.")
expect(evidence(paragraphBoundary, "sesame").first?.classification == .unresolved,
       "V2 blank line is not list continuation")

for text in [
    "eser miktarda susam ve findik", "iz miktarda susam icerebiir",
    "susam iceren urunlerle ayni hatta",
    "susam iceren urunlerle ayni tesiste uretilmemistir.",
    "susam iceren urunlerle ayni hatta uretilmistir mi?",
    "susam iceren urunlerle ayni ortamda muhafaza etmeyiniz.",
    "pisirme onerisi: susam ile birlikte servis ediniz.",
    "diger urun susam iceren urunlerle ayni tesiste uretilmistir.",
    "contains sesame, may contain nuts."
] {
    expect(inspect(text).flatMap(\.evidence).allSatisfy { ![.contains, .mayContain].contains($0.classification) },
           "V2 incomplete or unrelated declaration: \(text)")
}
let fuzzyFacility = evidence(inspect("stisam iceren urunlerle ayni tesiste uretilmistir."), "sesame")
expect(fuzzyFacility.first?.classification == .unresolved &&
       fuzzyFacility.first?.contextClassification == .mayContain, "V2 facility fuzzy evidence remains uncertain")
let facilityConflict = inspect("susam icermez. susam iceren urunlerle ayni hatta uretilmistir.").first
expect(facilityConflict?.hasConflictingEvidence == true, "V2 retains opposing evidence")

for text in [
    "icindekiler: ton baligi, bitkisel yag (aycicek), su, tuz.",
    "icindekiler: bitkisel yag (palm); ton baligi (%3,5), katkı maddesi (e300).",
    "icindekiler: karisim (bitkisel yag (aycicek), ton baligi (%12,5)); tuz."
] {
    expect(evidence(inspect(text), "fish").contains { $0.term == "ton baligi" && $0.classification == .contains },
           "Phase 2 isolates ingredient blockers: \(text)")
}

for (source, term, group) in [
    ("suttozu", "sut tozu", "milk"), ("peyniralti suyu", "peynir alti suyu", "milk"),
    ("peyniraltisuyu", "peynir alti suyu", "milk"), ("bugdayunu", "bugday unu", "gluten-cereals"),
    ("yumurta\nsarisi", "yumurta sarisi", "eggs"), ("soya\nlesitini", "soya lesitini", "soybeans")
] {
    let text = "icindekiler: bitkisel yag, \(source), tuz."
    let match = evidence(inspect(text), group).first { $0.term == term }
    expect(match?.classification == .contains && match?.matchedText == source && match?.matchKind == .wordBoundary,
           "Phase 2 deterministic boundary variation: \(source)")
    expect(match.map { (text as NSString).substring(with: $0.range) } == source,
           "Phase 2 boundary evidence offsets: \(source)")
}
expect(evidence(inspect("icindekiler: xbugdayunu, suttozuna."), "gluten-cereals")
    .allSatisfy { $0.matchKind != .wordBoundary } &&
       evidence(inspect("icindekiler: xbugdayunu, suttozuna."), "milk")
    .allSatisfy { $0.matchKind != .wordBoundary }, "Phase 2 variants still require full word boundaries")
expect(evidence(inspect("icindekiler: soya lesitini."), "soybeans")
    .contains { $0.term == "soya lesitini" && $0.matchKind == .exact && $0.classification == .contains },
    "Phase 2 ordinary catalog terms keep their original match kind")

let wrappedIngredients = inspect("icindekiler: su, bitkisel yag (aycicek), modifiye misir\nnisastasi, tuz, pastorize yumurta\nsarisi, yagsiz suttozu.")
expect(evidence(wrappedIngredients, "eggs").contains { $0.term == "yumurta sarisi" && $0.classification == .contains } &&
       evidence(wrappedIngredients, "milk").contains { $0.classification == .contains },
       "Phase 2 ingredient list continues through observable wrapping")
let nestedIngredients = inspect("icindekiler (toz karisim): bugday unu, iyotlu\ntuz, yag tozu (bitkisel yag (palm), sut proteini), aroma verici (muz; badem).")
expect(evidence(nestedIngredients, "gluten-cereals").contains { $0.classification == .contains } &&
       evidence(nestedIngredients, "milk").contains { $0.classification == .contains } &&
       evidence(nestedIngredients, "tree-nuts").allSatisfy { $0.classification == .unresolved },
       "Phase 2 qualified heading, nested wrap and flavor semicolon")
let wrappedParenthesis = inspect("icindekiler: seker, bitkisel yag (palm, tam\nhidrojenize palm), yagsiz suttozu.")
expect(evidence(wrappedParenthesis, "milk").contains { $0.classification == .contains },
       "Phase 2 closed parenthesis confirms ingredient continuation")
let coordinatedContains = inspect("alerjen bilgisi: findik ve sut urunu icerir.")
expect(evidence(coordinatedContains, "tree-nuts").contains { $0.classification == .contains } &&
       evidence(coordinatedContains, "milk").contains { $0.classification == .contains },
       "Phase 2 product suffix in a coordinated direct declaration")

for text in [
    "icindekiler: hindistan cevizi sutu, kakao yagi, bitkisel yag.",
    "icindekiler: hindistan cevizi sut, aroma verici (sut).",
    "balik pisirme onerileri: ton baligi ile servis ediniz.",
    "sut iceren urunlerle ayni ortamda saklamayiniz.",
    "icindekiler: su, aroma verici (badem aromasi), sut aromasi.",
    "icindekiler: susam. pisirme onerisi: ton baligi ile servis ediniz."
] {
    expect(inspect(text).filter { $0.groupID != "sesame" }.flatMap(\.evidence)
        .allSatisfy { $0.classification != .contains && $0.classification != .mayContain },
        "Phase 2 no positive from a reference or ambiguous source: \(text)")
}
let separateIngredient = inspect("icindekiler: badem sutu, sut aromasi, ton baligi, kakao yagi.")
expect(evidence(separateIngredient, "fish").contains { $0.classification == .contains } &&
       evidence(separateIngredient, "tree-nuts").contains { $0.memberID == "almond" && $0.classification == .contains } &&
       evidence(separateIngredient, "milk").allSatisfy { $0.classification != .contains },
       "Phase 2 blocked items do not remove valid siblings")
expect(evidence(inspect("icindekiler: kukurt doksit."), "sulfur-dioxide-sulfites")
    .allSatisfy { $0.classification == .unresolved && $0.sulfiteThreshold == .unresolved },
    "Phase 2 approximate sulfite cannot verify presence or threshold")
expect(inspect("icindekiler: bugdayunu. gluten icermez.").first?.hasConflictingEvidence == true,
       "Phase 2 deterministic boundary evidence participates in conflicts")

for text in ["alarjen uyarsi:gluten icermez.", "narjen uyansi:gluten icermez.",
             "gluten bulunmaz.", "glutensiz.", "gluten free.", "free from gluten.",
             "gluten free almond & apricot bisci", "gluten free chocolate & hazelnut cookies",
             "glutensiz cikolatali kurabiye"] {
    let claims = evidence(inspect(text), "gluten-cereals").filter { $0.classification == .negativeClaim }
    expect(claims.count == 1 && claims.first?.memberID == nil, "Phase 3 scoped gluten claim: \(text)")
}
for text in ["sut icermez.", "sut bulunmaz."] {
    expect(evidence(inspect(text), "milk").contains { $0.classification == .negativeClaim },
           "Phase 3 direct milk claim: \(text)")
}
for text in ["laktozsuz sut", "seker icermez.", "gluten iceren urunlerle ayni ortamda saklamayiniz.",
             "colyakli tuketiciler icin uygundur.", "gluten intoleransi olan bireyler icin uygundur.",
             "gluten icerme", "gluten bulunma", "sut icermez mi?", "gluten free factory",
             "free from gluten ingredients supplied separately", "gluten-free facility",
             "gluten free almond & apricot report",
             "diger urun: gluten icermez.", "alerjen uyarsi: gluten icermezse tuketiniz.",
             "gluten icermez, eger baska urunle karistirilmazsa."] {
    expect(inspect(text).flatMap(\.evidence).allSatisfy { $0.classification != .negativeClaim },
           "Phase 3 unrelated or incomplete claim: \(text)")
}
let lactose = inspect("icindekiler: sut. laktoz icermez.").first { $0.groupID == "milk" }
expect(lactose?.evidence.contains { $0.memberID == "lactose" && $0.classification == .negativeClaim } == true &&
       lactose?.primaryClassification == .contains && lactose?.hasConflictingEvidence == false,
       "Phase 3 lactose absence remains a member claim")
expect(inspect("laktoz icermez.").first?.primaryClassification == .unresolved,
       "Phase 3 lactose claim alone does not become milk absence")
for (text, positive) in [
    ("sut icermez, eser miktarda sut icerebilir.", AllergenClassification.mayContain),
    ("sut icerir ve sut icermez.", .contains)
] {
    let milk = inspect(text).first { $0.groupID == "milk" }
    expect(milk?.hasConflictingEvidence == true &&
           Set(milk?.evidence.map(\.classification) ?? []) == [positive, .negativeClaim],
           "Phase 3 preserves opposing evidence: \(text)")
}
let negativeList = inspect("alerjen uyarsi: sut, gluten ve yumurta bulunmaz.")
expect(Set(negativeList.filter { $0.primaryClassification == .negativeClaim }.compactMap(\.groupID)) ==
       ["milk", "gluten-cereals", "eggs"], "Phase 3 coordinated negative declaration")
expect(evidence(inspect("yer fistig bulunmaz."), "peanuts").contains {
    $0.classification == .unresolved && $0.contextClassification == .negativeClaim
}, "Phase 3 fuzzy negative remains unresolved")
expect(evidence(inspect("icindekiler: sut icerme."), "milk").allSatisfy { $0.classification == .unresolved },
       "Phase 3 partial negative cannot become a positive ingredient")

let intactWarnings: Set<String> = ["milk", "tree-nuts", "sesame"]
for text in [
    "eser miktarda sut, xxxxx, findik ve susam icerebilir.",
    "iz miktarda xxxxx, sut, findik, qqqqq ve susam icerebilir.",
    "eser miktarda\nxxxxx, sut, findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx,.\nfindik ve susam icerebilir.",
    "eser miktarda sut, xxxxx, findik\nsusam icerebilir."
] {
    let result = inspect(text)
    expect(Set(result.filter { $0.primaryClassification == .mayContain }.compactMap(\.groupID)) == intactWarnings,
           "Phase 4 exact items in intact precaution: \(text)")
    expect(result.flatMap(\.evidence).allSatisfy { item in
        (text as NSString).substring(with: item.range) == item.matchedText
    }, "Phase 4 original evidence offsets")
}

for text in [
    "eser miktarda xxxxx, qqqqq ve zzzzz icerebilir.",
    "eser miktarda sut, xxxxx, findik ve susam icerebi.",
    "eser miktarda sut, xxxxx, findik ve icerebilir.",
    "eser miktarda sut, findik ve icerebilir.",
    "eser miktarda sut, xxxxx. findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx,\n\nfindik ve susam icerebilir.",
    "eser miktarda sut, xxxxx,\ningredients: findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx, urunu serin yerde saklayiniz, findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx, corbayi pisiriniz, findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx, contains peanuts, findik ve susam icerebilir.",
    "eser miktarda sut, xxxxx, findik ve susam icerebilir mi?"
] {
    expect(evidence(inspect(text), "milk").allSatisfy { $0.classification != .mayContain },
           "Phase 4 no propagation across weak or unrelated context: \(text)")
}
let mixedPrecaution = inspect("sut icerir. eser miktarda sut, stisam, findik icerebilir. sut icermez.")
let mixedMilk = mixedPrecaution.first { $0.groupID == "milk" }
expect(mixedMilk?.hasConflictingEvidence == true &&
       Set(mixedMilk?.evidence.map(\.classification) ?? []) == [.contains, .mayContain, .negativeClaim],
       "Phase 4 preserves three claims and conflict")
expect(evidence(mixedPrecaution, "sesame").contains {
    $0.classification == .unresolved && $0.contextClassification == .mayContain
}, "Phase 4 fuzzy candidate remains uncertain in otherwise reliable list")
let partialSlot = inspect("eser miktarda badem, findik ve kaju fistigr icerebilir.")
expect(["almond", "hazelnut"].allSatisfy { member in
    evidence(partialSlot, "tree-nuts").contains { $0.memberID == member && $0.classification == .mayContain }
} && evidence(partialSlot, "tree-nuts").allSatisfy { $0.memberID != "cashew" || $0.classification == .unresolved },
       "Phase 4 an exact fragment in a broken slot cannot inherit the surrounding claim")

print("PASS: exact, fuzzy, Basmati, Biscotti, and Context Analysis V2 Phases 1–4 regressions")

// A product or derivative suffix may wrap inside an explicit precautionary list.
for text in [
    "iz miktarda susam, sut ve sut\nturevleri icerebilir.",
    "eser miktarda gluten, sut\nurunleri, soya ve susam icerebilir.",
    "eser miktarda badem, sut ve urunleri ile soya ve.\nurunlerini icerebilir."
] {
    let result = inspect(text)
    expect(evidence(result, "milk").contains { $0.classification == .mayContain },
           "V3 wrapped product suffix retains milk precaution: \(text)")
    expect(result.flatMap(\.evidence).allSatisfy {
        (text as NSString).substring(with: $0.range) == $0.matchedText
    }, "V3 preserves evidence ranges")
}
expect(evidence(inspect("iz miktarda susam, sut ve sut\nturevleri icerebilir."), "sesame")
    .contains { $0.classification == .mayContain }, "V3 retains neighboring exact term")
for text in [
    "eser miktarda susam, sut. urunleri icerebilir.",
    "eser miktarda susam, sut\n\nurunleri icerebilir.",
    "eser miktarda susam, sut\nurunleri ile icerebilir.",
    "eser miktarda susam, sut\nurunleri icerebi.",
    "eser miktarda susam, sut\nurunleri ile birlikte servis ediniz.",
    "eser miktarda susam, sut\nservis onerisi: urunleri icerebilir.",
    "eser miktarda susam, sut\nurunleri icerebilir mi?"
] {
    expect(evidence(inspect(text), "milk").allSatisfy { $0.classification == .unresolved },
           "V3 no scope across incomplete or unrelated continuation: \(text)")
}
let wrappedFuzzy = evidence(inspect("eser miktarda stisam, badem ve sut\nurunleri icerebilir."), "sesame")
expect(!wrappedFuzzy.isEmpty && wrappedFuzzy.allSatisfy {
    $0.classification == .unresolved && $0.contextClassification == .mayContain
}, "V3 never promotes fuzzy evidence")
print("PASS: Context Analysis V3 wrapped product suffix regressions")


// V3 Phase 2: explicit standalone claims with deliberately narrow scope.
for text in ["Sadece yumurta bulunur.", "Bu üründe yumurta bulunur.", "Bu üründe sadece yumurta bulunur."] {
    expect(evidence(inspect(text), "eggs").contains {
        $0.classification == .contains && $0.contextClassification == nil
    }, "V3 Phase 2 bounded presence: \(text)")
}
for text in [
    "Sadece yumurta bulunur mu?", "Sadece yumurta bulunur?",
    "Başka ürünlerde sadece yumurta bulunur.", "Sadece yumurta bulunursa tüketmeyiniz.",
    "Eser miktarda yumurta bulunur.", "Sadece yumurta aroması bulunur.",
    "Bu üründe yumurta bulunur ancak bu örnek başka ürüne aittir."
] {
    expect(!evidence(inspect(text), "eggs").contains { $0.classification == .contains },
        "V3 Phase 2 no positive scope leakage: \(text)")
}
expect(!evidence(inspect("Sadece fıstık bulunur."), nil).contains { $0.classification == .contains },
       "V3 Phase 2 ambiguous nut")
let englishPrecaution = inspect("May contain traces of milk, egg and wheat.")
for group in ["milk", "eggs", "gluten-cereals"] {
    expect(evidence(englishPrecaution, group).contains { $0.classification == .mayContain },
           "V3 Phase 2 complete English list: \(group)")
}
for text in [
    "May contain traces of milk, unknown and egg.",
    "May contain traces of milk free products.",
    "May contain traces of milk?",
    "May contain traces of milk if used with another product.",
    "Other products may contain traces of milk.",
    "May contain traces of milk, not egg.",
    "May contain traces of milk and",
    "May contain traces of milk and egg flavor."
] {
    expect(!evidence(inspect(text), "milk").contains { $0.classification == .mayContain },
           "V3 Phase 2 incomplete or conditional English list: \(text)")
}
print("PASS: Context Analysis V3 Phase 2 candidate controls")
