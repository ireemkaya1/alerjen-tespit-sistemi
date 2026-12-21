import Foundation

struct AllergenDetector {
    private struct Entry {
        let groupID: String?
        let name: String
        let memberID: String?
        let term: String
        let isCategory: Bool
        let needsContext: Bool
    }

    private struct Hit {
        let entry: Entry
        let range: NSRange
    }

    private let entries: [String: [Entry]]
    private let matcher: NSRegularExpression
    private let fuzzyTerms: [Int: [(entry: Entry, words: [String])]]

    private static let negativePredicates = ["icermez", "icermiyor", "icermemektedir", "bulunmaz"]
    private static let positivePredicates = ["icermektedir", "icerir"]
    private static let sharedProduction = #"\biceren\s+urunlerle\s+ayni\s+(?:hatta|tesiste)\s+uretilmistir\b"#
    private static let predicate = #"\b(?:"# +
        (negativePredicates + positivePredicates + ["icerebilir"]).joined(separator: "|") + #")\b|"# + sharedProduction
    private static let glutenFreeClaims = ["glutensiz", "glutensizdir", "gluten free", "free from gluten"]
    private static let trace = #"\b(?:eser|iz) miktarda\b"#
    private static let tracePrefix = #"^\s*(?:,\s*|(?:ve|ancak|fakat)\s+)?(?:bu urun\s+)?"# + trace + #"\s+"#
    private static let traceJoiner = #"(?:,|\bve(?:ya)?)\s*$"#
    private static let traceNoise = #"(?<=,|\bve)\.(?=[ \t]*\n)"#
    private static let productSuffix = #"\s+(?:urun(?:u|leri|lerini)|turev(?:i|leri|lerini))\b"#
    private static let precautionProductSuffix = #"(?:[ \t]+ve(?:\.(?=[ \t]*\n))?)?"# + productSuffix
    private static let shortItem = #"\p{L}+(?:\s+\p{L}+)?"#
    // These observed spellings change only word boundaries in catalog terms.
    private static let boundaryVariants = [
        "suttozu": "sut tozu", "yagsiz suttozu": "yagsiz sut tozu",
        "peyniralti suyu": "peynir alti suyu", "peyniraltisuyu": "peynir alti suyu",
        "peyniralti suyu tozu": "peynir alti suyu tozu", "peyniraltisuyu tozu": "peynir alti suyu tozu",
        "bugdayunu": "bugday unu"
    ]
    private static let flavorMarker = #"\b(?:aroma(?:\s+verici(?:ler)?)?|aromasi|aromali|flavou?r(?:ing)?)\b"#
    private static let instructions = #"\b(?:balik\s+)?pisirme\s+oneri(?:si|leri)\b|\b(?:hazirlanisi|hazirlik|hazirlama onerisi|servis onerisi|net miktar)\s*:"#
    private static let headings = #"\bal[ae]rjen uyarisi\b[ \t]*[:–—-]?|\buyari[ \t]*[:–—-]|\b(?:icindekiler|bilesenler|alerjen bilgisi|besin degeri|besin degerleri|beslenme bildirimi|besin ogeleri|enerji ve besin ogeleri|saklama kosullari|saklama talimati|muhafaza kosullari|kullanim talimati|uretici firma|uretici bilgileri|gida isletmecisi|mense ulke|allergen information|nutrition facts)\b[ \t]*:?|(?<!free from gluten )(?<!gluten free )\bingredients\b[ \t]*:?|\b(?:alerjenler|alerjen|uretici|storage)[ \t]*:"#
    // Require the colon and recognizable parts of both heading words.
    private static let warningPrefix = #"^\s*\p{L}{0,3}rjen\s+uya\p{L}{1,4}\s*:\s*"#
    private static let conditional = #"\b(?:eger|halinde|durumunda|mi|mu)\b|\?"#
    private static let qualifiedIngredientHeading = #"\b(?:icindekiler|bilesenler)\s*\((?:toz|kuru|sivi)\s+karisim\)\s*:"#
    private static let sectionBoundary = qualifiedIngredientHeading + "|" + headings + "|" + instructions +
        #"|[\n;!?]|(?<![0-9])\.|\.(?![0-9])"#
    private static let unrelated = #"\b(?:ambalaj|muhafaza|saklayiniz|saklama|tuketiniz|intoleransi|uygundur|urunlerle|aromali|aromasi)\b"#
    private static let qualifiers = [
        "milk": #"\b(?:(?:soya|yulaf|badem|pirinc|hindistan cevizi|bitkisel) (?:bazli )?sutu?|(?:soy|soya|oat|almond|rice|coconut|plant|plant-based) milk|(?:peanut|almond|cocoa) butter|(?:soy|oat|coconut|plant|plant-based|vegan|bitkisel) (?:cream|cheese|yogurt|yoghurt|krema|peynir))\b"#,
        "gluten-cereals": #"\bmisir irmi(?:gi|k)\b"#,
        "fish": #"\bmurekkep bali(?:gi|k)\b"#,
        "tree-nuts": #"\bhindistan cevi(?:zi|z)\b"#
    ]

    init(catalog: AllergenCatalog) throws {
        var terms: [Entry] = []
        for group in catalog.allergens {
            for (memberID, items) in [(nil as String?, group.terms)] +
                group.members.map({ (Optional($0.id), $0.terms) }) {
                for term in items {
                    terms.append(Entry(
                        groupID: group.id, name: group.name, memberID: memberID, term: term.value,
                        isCategory: term.kind == "group",
                        needsContext: ["arachis", "tofu", "tempeh", "tahin", "tahini", "scallop", "cream", "krema",
                                       "balik jelatini", "fish gelatin"].contains(term.value)
                    ))
                }
            }
        }
        if let gluten = catalog.allergens.first(where: { $0.id == "gluten-cereals" }) {
            for term in Self.glutenFreeClaims {
                terms.append(Entry(groupID: gluten.id, name: gluten.name, memberID: nil,
                                   term: term, isCategory: true, needsContext: false))
            }
        }
        for term in ["fistik", "fistigi"] {
            terms.append(Entry(groupID: nil, name: "Türü belirlenemeyen fıstık", memberID: nil,
                               term: term, isCategory: false, needsContext: true))
        }

        let eligible = terms.filter {
            !$0.needsContext && !Self.glutenFreeClaims.contains($0.term) &&
                $0.term.allSatisfy { $0.isLetter || $0 == " " }
        }
            .map { (entry: $0, words: $0.term.components(separatedBy: " ")) }
        fuzzyTerms = Dictionary(grouping: eligible, by: { $0.words.count })

        let termEntries = Dictionary(grouping: terms, by: \.term)
        entries = termEntries
        let alternatives = (Array(termEntries.keys) + Self.boundaryVariants.keys.filter {
            termEntries[Self.boundaryVariants[$0] ?? ""] != nil
        }).sorted {
            $0.count == $1.count ? $0 < $1 : $0.count > $1.count
        }.map { term in
            term.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }
                .joined(separator: #"\s+"#)
        }
        let patterns = alternatives + [#"e[ -](?:220|221|222|223|224|226|227|228)"#]
        matcher = try NSRegularExpression(pattern: #"\b(?:"# + patterns.joined(separator: "|") + #")\b"#)
    }

    func detect(in text: String) -> [AllergenDetection] {
        let input = text as NSString
        var grouped: [String?: [AllergenEvidence]] = [:]
        var names: [String?: String] = [:]
        var order: [String?] = []
        var ingredients = false
        var cursor = 0

        func inspect(_ range: NSRange) {
            for (entry, evidence) in inspectStatement(input.substring(with: range), offset: range.location,
                                                      ingredients: ingredients) {
                if grouped[entry.groupID] == nil {
                    order.append(entry.groupID)
                    names[entry.groupID] = entry.name
                }
                grouped[entry.groupID, default: []].append(evidence)
            }
        }

        let boundaries = Self.matches(Self.sectionBoundary, in: text)
        for (index, boundary) in boundaries.enumerated() {
            let before = NSRange(location: cursor, length: boundary.range.location - cursor)
            let label = input.substring(with: boundary.range).trimmingCharacters(in: .whitespaces)
            let preceding = input.substring(with: before)
            if label == ";", ingredients, Self.hasOpenComponent(in: preceding) { continue }
            if label == ".", Self.hasOpenTrace(in: preceding),
               !Self.matches(Self.traceJoiner, in: preceding).isEmpty,
               index + 1 < boundaries.count {
                let gap = NSRange(location: NSMaxRange(boundary.range),
                                  length: boundaries[index + 1].range.location - NSMaxRange(boundary.range))
                if input.substring(with: gap).trimmingCharacters(in: .whitespaces).isEmpty,
                   input.substring(with: boundaries[index + 1].range) == "\n" { continue }
            }
            if label == "\n" {
                let nextStart = NSMaxRange(boundary.range)
                let nextEnd = index + 1 < boundaries.count ? boundaries[index + 1].range.location : input.length
                let right = input.substring(with: NSRange(location: nextStart, length: nextEnd - nextStart))
                if continuesAllergenList(before: preceding, after: right) ||
                    continuesPrecautionList(before: preceding, after: right) ||
                    (ingredients && Self.continuesIngredientLines(before: preceding, after: right)) { continue }
            }
            // A question mark remains visible to claim validation.
            inspect(label == "?" ? NSRange(location: before.location, length: before.length + 1) : before)
            let delimiter = label.contains("(") ? "icindekiler" :
                label.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
            switch delimiter {
            case "icindekiler", "bilesenler":
                let end = NSMaxRange(boundary.range)
                ingredients = label.hasSuffix(":") ||
                    (end < input.length && input.character(at: end) == 10)
            case "\n":
                let line = input.substring(with: before).trimmingCharacters(in: .whitespaces)
                ingredients = ingredients && (line.isEmpty || line.hasSuffix(","))
            case ";":
                // A semicolon separates components inside an explicitly opened ingredient section.
                break
            default:
                ingredients = false
            }
            cursor = NSMaxRange(boundary.range)
        }
        inspect(NSRange(location: cursor, length: input.length - cursor))

        return order.compactMap { id in
            guard let name = names[id], let items = grouped[id] else { return nil }
            let exact = items.filter { $0.matchKind.isDeterministic }
            let ranked = items.filter { item in
                item.matchKind.isDeterministic || !exact.contains {
                    $0.memberID == item.memberID && $0.classification == item.contextClassification
                }
            }.sorted {
                if $0.strength != $1.strength { return $0.strength.rawValue > $1.strength.rawValue }
                return $0.range.location < $1.range.location
            }
            var distinct: [AllergenEvidence] = []
            for item in ranked where !distinct.contains(where: {
                $0.term == item.term && $0.memberID == item.memberID &&
                $0.classification == item.classification && $0.context == item.context &&
                $0.matchedText == item.matchedText && $0.matchKind == item.matchKind
            }) {
                distinct.append(item)
            }
            return AllergenDetection(groupID: id, name: name, evidence: distinct)
        }
    }

    private func continuesAllergenList(before left: String, after right: String) -> Bool {
        let leftLine = left.components(separatedBy: "\n").last ?? ""
        let leftSource = leftLine as NSString
        let rightSource = right as NSString
        guard !leftLine.isEmpty, !right.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        let combined = leftLine + "\n" + right
        let boundary = leftSource.length
        if Self.matches(Self.sharedProduction, in: combined).contains(where: {
            $0.range.location < boundary && NSMaxRange($0.range) > boundary
        }) {
            return true
        }
        if matcher.matches(in: combined, range: NSRange(combined.startIndex..., in: combined)).contains(where: {
            $0.range.location < boundary && NSMaxRange($0.range) > boundary &&
            (combined as NSString).substring(with: $0.range) != "gluten\nfree"
        }) {
            return true
        }
        if !Self.matches(Self.trace + #"\s*$"#, in: leftLine).isEmpty,
           matcher.firstMatch(in: right, range: NSRange(location: 0, length: rightSource.length))?.range.location == 0 {
            return true
        }
        guard let last = matcher.matches(in: leftLine, range: NSRange(location: 0, length: leftSource.length)).last else {
            return false
        }

        let trailing = leftSource.substring(from: NSMaxRange(last.range))
            .replacingOccurrences(of: "^" + Self.productSuffix, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        if trailing.isEmpty,
           !Self.matches(#"^\s*(?:\bicerebilir\b|"# + Self.sharedProduction + ")", in: right).isEmpty {
            return true
        }
        let positive = #"\b(?:"# + Self.positivePredicates.joined(separator: "|") + #")\b"#
        if ["ve", ", ve"].contains(trailing),
           !Self.matches(#"^\s*"# + Self.shortItem + #"\s+"# + positive, in: right).isEmpty {
            return true
        }
        guard let first = matcher.firstMatch(in: right, range: NSRange(location: 0, length: rightSource.length)) else {
            return false
        }
        let leading = rightSource.substring(to: first.range.location).trimmingCharacters(in: .whitespaces)
        let joiners = [",", "ve", "veya", ", ve", ", veya"]
        // Preserve the original newline and offsets. Only an explicit joiner can bridge it.
        return (trailing.isEmpty && joiners.contains(leading)) ||
            (joiners.contains(trailing) && (leading.isEmpty || ["ve", "veya"].contains(leading)))
    }

    private static func hasOpenTrace(in text: String) -> Bool {
        guard let last = matches(trace, in: text).last else { return false }
        let tail = (text as NSString).substring(from: NSMaxRange(last.range))
        return matches(predicate, in: tail).isEmpty
    }

    private func continuesPrecautionList(before left: String, after right: String) -> Bool {
        guard Self.hasOpenTrace(in: left),
              !right.trimmingCharacters(in: .whitespaces).isEmpty,
              Self.matches(Self.unrelated + #"|\b(?:ingredients|contains|storage|pisir\p{L}*)\b"#,
                           in: right).isEmpty else { return false }
        let preceding = left.trimmingCharacters(in: .whitespaces).replacingOccurrences(
            of: #"(,|\bve)\.$"#, with: "$1", options: .regularExpression)
        if !Self.matches(Self.trace + #"\s*$|"# + Self.traceJoiner, in: preceding).isEmpty {
            return !Self.matches(#"^\s*(?:icerebilir\b|\p{L}+(?:[ \t]+\p{L}+){0,2}\s*(?:,|\bve(?:ya)?\b|\bicerebilir\b))"#,
                                 in: right).isEmpty
        }
        let leftRange = NSRange(preceding.startIndex..., in: preceding)
        let rightRange = NSRange(right.startIndex..., in: right)
        if let last = matcher.matches(in: preceding, range: leftRange).last {
            let trailing = (preceding as NSString).substring(from: NSMaxRange(last.range))
            let continuation = trailing + "\n" + right
            if !Self.matches("^" + Self.precautionProductSuffix + #"\s*(?=,|\b(?:ve|ile|icerebilir)\b)"#,
                             in: continuation).isEmpty {
                return true
            }
        }
        guard let last = matcher.matches(in: preceding, range: leftRange).last,
              NSMaxRange(last.range) == leftRange.length,
              let first = matcher.firstMatch(in: right, range: rightRange),
              (right as NSString).substring(to: first.range.location).trimmingCharacters(in: .whitespaces).isEmpty else {
            return false
        }
        let tail = (right as NSString).substring(from: NSMaxRange(first.range))
        return !Self.matches(#"^\s*(?:,|\bve(?:ya)?\b|\bicerebilir\b)"#, in: tail).isEmpty
    }

    private func inspectStatement(_ statement: String, offset: Int, ingredients: Bool) -> [(Entry, AllergenEvidence)] {
        let source = statement as NSString
        // A parenthetical declaration has its own scope within the surrounding ingredient list.
        let declarations = Self.matches(#"\([^()]*"# + Self.predicate + #"[^()]*\)"#, in: statement)
            .filter { matcher.firstMatch(in: statement, range: $0.range) != nil }
        var scopes: [NSRange] = []
        var start = 0
        for declaration in declarations {
            scopes.append(NSRange(location: start, length: declaration.range.location - start))
            scopes.append(declaration.range)
            start = NSMaxRange(declaration.range)
        }
        scopes.append(NSRange(location: start, length: source.length - start))

        return scopes.flatMap { scope in
            let local = source.substring(with: scope)
            let localSource = local as NSString
            let entire = NSRange(location: 0, length: localSource.length)
            let qualifiedRanges = Self.qualifiers.mapValues { Self.matches($0, in: local).map(\.range) }
            let exactMatches = matcher.matches(in: local, range: entire)
            let hits: [Hit] = exactMatches.flatMap { match in
                let value = localSource.substring(with: match.range).split(whereSeparator: \.isWhitespace).joined(separator: " ")
                let key = value.hasPrefix("e ") || value.hasPrefix("e-")
                    ? value.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "")
                    : Self.boundaryVariants[value] ?? value
                return (entries[key] ?? []).compactMap { entry -> Hit? in
                    if let id = entry.groupID,
                       qualifiedRanges[id]?.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) == true {
                        return nil
                    }
                    return Hit(entry: entry, range: match.range)
                }
            }
            let predicates = Self.matches(Self.predicate, in: local)
            let exactEvidence = hits.map { hit in
                let (classification, strength, reason, threshold) = classify(
                    hit, hits: hits, predicates: predicates, local: local, ingredients: ingredients
                )
                let matched = localSource.substring(with: hit.range)
                let kind: AllergenMatchKind = matched.contains("\n") ||
                    (Self.boundaryVariants[matched.split(whereSeparator: \.isWhitespace).joined(separator: " ")] != nil)
                    ? .wordBoundary : .exact
                return (hit.entry, AllergenEvidence(
                    memberID: hit.entry.memberID, term: hit.entry.term,
                    matchedText: matched, matchKind: kind,
                    range: NSRange(location: offset + scope.location + hit.range.location, length: hit.range.length),
                    context: statement.trimmingCharacters(in: .whitespacesAndNewlines),
                    classification: classification, contextClassification: nil,
                    strength: strength, reason: reason, sulfiteThreshold: threshold
                ))
            }
            let fuzzyEvidence = approximateHits(
                in: local, blocked: exactMatches.map(\.range) + qualifiedRanges.values.flatMap { $0 },
                exact: hits, predicates: predicates, ingredients: ingredients
            ).map { candidate in
                let hit = candidate.hit
                return (hit.entry, AllergenEvidence(
                    memberID: hit.entry.memberID, term: hit.entry.term,
                    matchedText: localSource.substring(with: hit.range), matchKind: .fuzzy(distance: candidate.distance),
                    range: NSRange(location: offset + scope.location + hit.range.location, length: hit.range.length),
                    context: statement.trimmingCharacters(in: .whitespacesAndNewlines),
                    classification: .unresolved, contextClassification: candidate.context, strength: .mention,
                    reason: "OCR ifadesi alerjen terimine benziyor. Yaklaşık eşleşme kesin kanıt değildir.",
                    sulfiteThreshold: hit.entry.groupID == "sulfur-dioxide-sulfites" ? .unresolved : nil
                ))
            }
            return exactEvidence + fuzzyEvidence
        }
    }

    private func classify(
        _ hit: Hit, hits: [Hit], predicates: [NSTextCheckingResult], local: String, ingredients: Bool
    ) -> (AllergenClassification, AllergenEvidenceStrength, String, SulfiteThreshold?) {
        let entry = hit.entry
        let source = local as NSString
        let unresolved: AllergenClassification = .unresolved

        if entry.groupID == nil {
            return (unresolved, .mention, "İfade fıstığın türünü belirtmiyor.", nil)
        }
        if entry.groupID == "gluten-cereals", Self.glutenFreeClaims.contains(entry.term) {
            if Self.isGlutenFreeDeclaration(hit, in: source) {
                return (.negativeClaim, .explicitStatement, "Gluten için açık bir yokluk beyanı var.", nil)
            }
            return (unresolved, .mention, "Gluten yokluğu ifadesinin ürüne ait açık bir beyan olduğu doğrulanamadı.", nil)
        }
        // V3 Phase 2 candidate: exact, bounded claim forms only.
        // Do not infer a missing ingredient heading or expand uncertain OCR matches.
        if entry.groupID != "sulfur-dioxide-sulfites", !entry.needsContext,
           Self.isBoundedPresenceClaim(hit, in: source) {
            return (.contains, .explicitStatement, "Terim açık ve sınırlı bulunur beyanına bağlı.", nil)
        }
        if entry.groupID != "sulfur-dioxide-sulfites", !entry.needsContext,
           Self.isBoundedEnglishPrecaution(hit, hits: hits, in: source) {
            return (.mayContain, .explicitStatement, "Terim açık İngilizce ihtiyati beyana bağlı.", nil)
        }
        let claim = Self.linkedClaim(for: hit, hits: hits, predicates: predicates, in: source)
        if entry.groupID == "sulfur-dioxide-sulfites" {
            let threshold = Self.sulfiteThreshold(in: local)
            if claim == .negativeClaim {
                return (.negativeClaim, .explicitStatement, "Etikette sülfit bulunmadığı beyan ediliyor.", threshold)
            }
            if threshold == .exceeded, claim != .mayContain {
                return (.contains, .explicitStatement, "Tüketime hazır ürün için belirtilen toplam SO₂, bildirim eşiğini aşıyor.", threshold)
            }
            if claim == .mayContain {
                return (.mayContain, .explicitStatement, "İhtiyati sülfit beyanı var. Bu beyan tek başına konsantrasyonu göstermez.", threshold)
            }
            let reason = threshold == .atOrBelow
                ? "Belirtilen toplam SO₂, bildirim eşiğini aşmıyor."
                : "Sülfit adı veya E kodu bulundu. Tüketime hazır ürünün toplam SO₂ konsantrasyonu doğrulanamadı."
            if claim == .contains {
                return (.contains, .explicitStatement, "Etikette sülfit bulunduğu beyan ediliyor. " + reason, threshold)
            }
            return (unresolved, .mention, reason, threshold)
        }
        if let claim {
            let reason: String
            switch claim {
            case .contains: reason = "Terim açık bir içerik beyanına bağlı."
            case .mayContain: reason = "Terim ihtiyati veya eser miktar beyanına bağlı."
            case .negativeClaim: reason = "Terim açık bir yokluk beyanına bağlı."
            case .unresolved: reason = "Beyanın kapsamı belirlenemedi."
            }
            return (claim, .explicitStatement, reason, nil)
        }
        if ingredients, predicates.isEmpty, !entry.isCategory, !entry.needsContext,
           Self.matches(Self.trace, in: local).isEmpty, !local.contains("?"),
           Self.isIngredientEvidence(hit, in: source) {
            return (.contains, .ingredientList, "Terim, belirlenen içindekiler bölümünde bileşen olarak geçiyor.", nil)
        }
        return (unresolved, .mention, "Terimin bileşen veya açık bir alerjen beyanı olduğu doğrulanamadı.", nil)
    }

    private static func isBoundedPresenceClaim(_ hit: Hit, in source: NSString) -> Bool {
        let prefix = source.substring(to: hit.range.location).trimmingCharacters(in: .whitespaces)
        let suffix = source.substring(from: NSMaxRange(hit.range))
        // A full standalone declaration; do not accept bare mentions, questions,
        // conditions, aroma descriptions or surrounding product references.
        return ["sadece", "bu urunde", "bu urunde sadece"].contains(prefix) &&
            !matches(#"^\s+bulunur\s*$"#, in: suffix).isEmpty &&
            !source.substring(with: hit.range).contains("\n") &&
            !needsExceptionReview(hit.entry, in: source as String)
    }

    private static func isBoundedEnglishPrecaution(_ hit: Hit, hits: [Hit], in source: NSString) -> Bool {
        let text = source as String
        guard !text.contains("\n"),
              let prefix = matches(#"^\s*may contain traces of\s+"#, in: text).first,
              hit.range.location >= NSMaxRange(prefix.range) else { return false }
        let start = NSMaxRange(prefix.range)
        // Only exact, complete catalogue slots: no unknown fragments or unverified plural aliases.
        let separators = matches(#",\s*(?:and\s+|or\s+)?|\s+(?:and|or)\s+"#, in: text)
            .filter { $0.range.location >= start }
        var slotStart = start
        var slots: [NSRange] = []
        for separator in separators {
            slots.append(NSRange(location: slotStart, length: separator.range.location - slotStart))
            slotStart = NSMaxRange(separator.range)
        }
        slots.append(NSRange(location: slotStart, length: source.length - slotStart))
        guard !slots.isEmpty else { return false }
        return slots.allSatisfy { slot in
            let slotText = source.substring(with: slot)
            let value = slotText.trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty else { return false }
            return hits.contains { item in
                item.entry.groupID != nil && !item.entry.needsContext &&
                item.range.location >= slot.location && NSMaxRange(item.range) <= NSMaxRange(slot) &&
                source.substring(with: item.range) == value &&
                !needsExceptionReview(item.entry, in: value)
            }
        } && slots.contains { slot in
            hit.range.location >= slot.location && NSMaxRange(hit.range) <= NSMaxRange(slot) &&
            source.substring(with: hit.range) == source.substring(with: slot).trimmingCharacters(in: .whitespaces)
        }
    }

    private static func isGlutenFreeDeclaration(_ hit: Hit, in source: NSString) -> Bool {
        guard !source.substring(with: hit.range).contains("\n") else { return false }
        let prefix = source.substring(to: hit.range.location)
            .replacingOccurrences(of: warningPrefix, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        guard ["", "bu urun", "urun", "this product is"].contains(prefix) else { return false }
        let suffix = source.substring(from: NSMaxRange(hit.range)).trimmingCharacters(in: .whitespaces)
        if suffix.isEmpty { return true }
        guard prefix.isEmpty else { return false }
        // A food title can carry the claim. Descriptions of a site, a supplier or other foods cannot.
        let turkishTitle = #"^(?:\p{L}+(?:li|lu)(?:\s+ve)?\s+){0,3}(?:ekmek|kurabiye|biskuvi|kek|kraker|makarna|gofret|un)$"#
        let englishTitle = #"^(?:\p{L}+\s+){0,3}(?:bread|biscuits?|cookies?|cakes?|crackers?|pasta|waffles?|flour)$"#
        if !matches(#"\b(?:for|from|with|no|not|containing|facility|factory|supplier|products?|brand|recipe|storage|uretici|fabrika|tesis|tarif)\b"#,
                    in: suffix).isEmpty { return false }
        if hit.entry.term == "glutensiz" { return !matches(turkishTitle, in: suffix).isEmpty }
        if hit.entry.term != "gluten free" { return false }
        if !matches(englishTitle, in: suffix).isEmpty { return true }
        let flavor = #"(?:almond|apricot|apple|banana|chocolate|coconut|hazelnut|lemon|orange|vanilla)"#
        let foodStem = #"(?:bisc|cooki|crack|waffl)\p{L}{1,5}"#
        return !matches("^" + flavor + #"\s*&\s*"# + flavor + "(?:\\s+" + foodStem + ")?$", in: suffix).isEmpty
    }

    private static func continuesIngredientLines(before left: String, after right: String) -> Bool {
        guard !left.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              matches(predicate + "|" + trace + "|" + unrelated, in: right).isEmpty else { return false }
        if !matches(#"^\s*(?:nisastasi|unu|tozu|sarisi|aki|proteini|suyu|lesitini|kepegi)\b[^,\n]*,"#, in: right).isEmpty {
            return true
        }
        if !matches(#"\biyotlu\s*$"#, in: left).isEmpty,
           !matches(#"^\s*tuz\s*,"#, in: right).isEmpty { return true }
        if !matches(#"\bpastorize\s*$"#, in: left).isEmpty,
           !matches(#"^\s*(?:inek\s+sutu|yumurta)\b[^,\n]*,"#, in: right).isEmpty { return true }
        return hasOpenComponent(in: left) && !matches(#"^[^\n)\]]*[)\]]\s*,"#, in: right).isEmpty
    }

    private static func hasOpenComponent(in text: String) -> Bool {
        var depth = 0
        for character in text {
            if character == "(" || character == "[" { depth += 1 }
            if character == ")" || character == "]" { depth = max(0, depth - 1) }
        }
        return depth > 0
    }

    private static func isIngredientEvidence(_ hit: Hit, in source: NSString) -> Bool {
        // Percentages such as %3,5 belong to one item. Other commas and brackets
        // separate sibling or nested items; only flavor wrappers affect their descendants.
        let delimiters = matches(#"(?<![0-9]),|,(?![0-9])|[;()\[\]]"#, in: source as String)
        var start = 0
        var enclosingFlavor: [Bool] = []
        for delimiter in delimiters where delimiter.range.location < hit.range.location {
            let symbol = source.substring(with: delimiter.range)
            if symbol == "(" || symbol == "[" {
                let prefix = source.substring(with: NSRange(location: start, length: delimiter.range.location - start))
                enclosingFlavor.append(!matches(flavorMarker, in: prefix).isEmpty)
            } else if (symbol == ")" || symbol == "]") && !enclosingFlavor.isEmpty {
                enclosingFlavor.removeLast()
            }
            start = NSMaxRange(delimiter.range)
        }
        let end = delimiters.first { $0.range.location >= NSMaxRange(hit.range) }?.range.location ?? source.length
        let component = source.substring(with: NSRange(location: start, length: end - start))
        let blockers = unrelated + "|" + flavorMarker +
            #"|\b(?:free|without|vegan|bitkisel|glutensiz|icerme\p{L}*|bulunma\p{L}*|yok|yoktur)\b"#
        return !enclosingFlavor.contains(true) && matches(blockers, in: component).isEmpty &&
            !needsExceptionReview(hit.entry, in: component)
    }

    private static func linkedClaim(
        for hit: Hit, hits: [Hit], predicates: [NSTextCheckingResult], in source: NSString,
        allowsUnknownItem: Bool = true
    ) -> AllergenClassification? {
        guard let next = predicates.first(where: { $0.range.location >= NSMaxRange(hit.range) }) else {
            return nil
        }
        let previousEnd = predicates.last(where: { NSMaxRange($0.range) <= hit.range.location })
            .map { NSMaxRange($0.range) } ?? 0
        let end = next.range.location
        let word = source.substring(with: next.range)
        let isNegative = negativePredicates.contains(word)
        let clause = source.substring(with: NSRange(location: previousEnd, length: end - previousEnd))
        let headingLength = isNegative && previousEnd == 0 ? matches(warningPrefix, in: clause).first?.range.length ?? 0 : 0
        let start = previousEnd + headingLength
        let list = NSMutableString(string: source.substring(with: NSRange(location: start, length: end - start)))
        // Remove only whole matched terms. What remains must look like a declaration list.
        let positions = Set(hits.map(\.range)).filter {
            $0.location >= start && NSMaxRange($0) <= end
        }.sorted { $0.location < $1.location }
        guard hit.range.location >= start else { return nil }
        let isSharedProduction = !matches(sharedProduction, in: word).isEmpty
        let beforePredicate = list as String
        let isPrecaution = word == "icerebilir" || isSharedProduction || !matches(trace, in: beforePredicate).isEmpty
        let marker = "\u{FFFC}"
        let target = "\u{FFFD}"
        for (index, range) in positions.enumerated().reversed() {
            let nextStart = index + 1 < positions.count ? positions[index + 1].location : end
            let gap = source.substring(with: NSRange(location: NSMaxRange(range), length: nextStart - NSMaxRange(range)))
            var replacement = range == hit.range ? target : marker
            let suffixLength: Int
            if word == "icerebilir", !matches(trace, in: beforePredicate).isEmpty {
                let joinedSuffix = "^" + precautionProductSuffix + #"\s+ile\s*$"#
                if index + 1 < positions.count, let suffix = matches(joinedSuffix, in: gap).first {
                    suffixLength = suffix.range.length
                    replacement += ","
                } else {
                    suffixLength = matches("^" + precautionProductSuffix, in: gap).first?.range.length ?? 0
                }
            } else {
                suffixLength = isPrecaution || positivePredicates.contains(word) || isNegative
                    ? matches("^" + productSuffix, in: gap).first?.range.length ?? 0 : 0
            }
            list.replaceCharacters(in: NSRange(location: range.location - start, length: range.length + suffixLength),
                                   with: replacement)
        }
        let markedList = list as String
        if word == "icerebilir", !matches(traceJoiner, in: markedList).isEmpty { return nil }
        let remaining = markedList.replacingOccurrences(of: marker, with: " ")
            .replacingOccurrences(of: target, with: " ")
        let allowed = #"\b(?:bu urun|urun|alerjenler|veya|ve|ancak|fakat|eser miktarda|iz miktarda)\b|[\s,:()/]"#
        let allItemsRecognized = remaining.replacingOccurrences(of: allowed, with: "", options: .regularExpression).isEmpty
        let tail = source.substring(from: NSMaxRange(next.range))
        let tolerant = allowsUnknownItem && word == "icerebilir" &&
            matches(conditional, in: tail).isEmpty && hasBoundedPrecautionList(markedList, marker: marker, target: target)
        guard allItemsRecognized || tolerant || (
            allowsUnknownItem && positivePredicates.contains(word) &&
            hasRecognizedListBeforeUnknown(positions, start: previousEnd, end: end, in: source)
        ) else {
            return nil
        }
        if isNegative, !matches(conditional, in: tail).isEmpty || !matches(trace, in: beforePredicate).isEmpty {
            return nil
        }
        let startsNewTraceClause = !matches(#"^[\s)]*(?:,|\b(?:ve|ancak|fakat)\b)?\s*"# + trace, in: tail).isEmpty
        if isSharedProduction, !startsNewTraceClause,
           !matches(#"^[\s)–—-]*$"#, in: tail).isEmpty {
            return .mayContain
        }
        if isSharedProduction { return nil }
        if !startsNewTraceClause {
            guard matches(#"\b(?:eger|halinde|durumunda)\b"#, in: tail).isEmpty else { return nil }
            if let following = predicates.first(where: { $0.range.location > next.range.location }),
               !hits.contains(where: {
                   $0.range.location >= NSMaxRange(next.range) && NSMaxRange($0.range) <= following.range.location
               }) {
                return nil
            }
        }
        guard startsNewTraceClause ||
            !matches(#"^[\s)]*(?:[–—-]*\s*$|,|\b(?:ve|ancak|fakat)\b)"#, in: tail).isEmpty ||
            predicates.contains(where: { $0.range.location > next.range.location }) else {
            return nil
        }
        if isNegative { return .negativeClaim }
        if word == "icerebilir" || !matches(trace, in: remaining).isEmpty { return .mayContain }
        return .contains
    }

    private static func hasBoundedPrecautionList(_ list: String, marker: String, target: String) -> Bool {
        guard let prefix = matches(tracePrefix, in: list).first else { return false }
        let markers = "[" + marker + target + "]"
        let body = (list as NSString).substring(from: NSMaxRange(prefix.range))
            .replacingOccurrences(of: traceNoise, with: "", options: .regularExpression)
            .replacingOccurrences(of: "(" + markers + #")[ \t]*\n[ \t]*(?="# + markers + ")", with: "$1,",
                                  options: .regularExpression)
        let slots = body.replacingOccurrences(of: #",\s*(?:ve(?:ya)?\s+)?|\s+ve(?:ya)?\s+"#,
                                              with: "|", options: .regularExpression)
            .components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !body.contains("|"), slots.contains(target) else { return false }
        let known = slots.count { $0 == marker || $0 == target }
        let unknown = slots.filter { $0 != marker && $0 != target }
        let blockers = unrelated + #"|\b(?:icer\p{L}*|bulun\p{L}*|uret\p{L}*|pisir\p{L}*|hazir\p{L}*|tuket\p{L}*|sakla\p{L}*|urun|urunler|diger|icin|degil|yok|eger|uyari|free|from|may|contains?|with|without|ingredients|storage|warning)\b"#
        return known >= 2 && unknown.count <= min(2, known) && unknown.allSatisfy {
            !matches(#"^[a-z]+(?:[ \t]+[a-z]+)?$"#,
                     in: $0.replacingOccurrences(of: marker, with: "x")).isEmpty &&
                matches(blockers, in: $0).isEmpty
        }
    }

    private static func hasRecognizedListBeforeUnknown(
        _ terms: [NSRange], start: Int, end: Int, in source: NSString
    ) -> Bool {
        guard terms.count >= 2, let first = terms.first, let last = terms.last else { return false }
        let prefix = source.substring(with: NSRange(location: start, length: first.location - start))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard ["", "bu urun", "urun"].contains(prefix) else { return false }
        for (left, right) in zip(terms, terms.dropFirst()) {
            let gap = source.substring(with: NSRange(location: NSMaxRange(left), length: right.location - NSMaxRange(left)))
            guard !matches(#"^\s*(?:,\s*(?:ve\s+)?|\bve\s+)$"#, in: gap).isEmpty else { return false }
        }
        // One short, explicitly conjoined item may be unreadable. Only exact hits get evidence.
        let tail = source.substring(with: NSRange(location: NSMaxRange(last), length: end - NSMaxRange(last)))
        guard let match = matches(#"^\s*,?\s+ve\s+("# + shortItem + #")\s*$"#, in: tail).first else { return false }
        let unknown = (tail as NSString).substring(with: match.range(at: 1))
        return matches(trace + "|" + unrelated + #"|\b(?:eger|halinde|durumunda|degil|yok|olabilir|bitkisel|ve|veya)\b"#,
                       in: unknown).isEmpty
    }

    private func approximateHits(
        in text: String, blocked: [NSRange], exact: [Hit],
        predicates: [NSTextCheckingResult], ingredients: Bool
    ) -> [(hit: Hit, distance: Int, context: AllergenClassification)] {
        let outsideSharedProduction = text.replacingOccurrences(of: Self.sharedProduction, with: "", options: .regularExpression)
        guard ingredients || !predicates.isEmpty,
              Self.matches(Self.unrelated, in: outsideSharedProduction).isEmpty else { return [] }
        let source = text as NSString
        let tokens = Self.matches(#"\b\p{L}+\b"#, in: text)
        let words = tokens.map { source.substring(with: $0.range) }
        var claimed = blocked + predicates.map(\.range)
        var candidates: [(hit: Hit, distance: Int)] = []

        for count in fuzzyTerms.keys.sorted(by: >) where count <= words.count {
            for start in 0...(words.count - count) {
                let end = start + count
                let range = NSRange(location: tokens[start].range.location,
                                    length: NSMaxRange(tokens[end - 1].range) - tokens[start].range.location)
                guard !claimed.contains(where: { NSIntersectionRange($0, range).length > 0 }),
                      source.substring(with: range) == words[start..<end].joined(separator: " ") else { continue }
                let ranked = (fuzzyTerms[count] ?? []).compactMap { candidate -> (Entry, Int)? in
                    let differences = zip(words[start..<end], candidate.words).filter { $0.0 != $0.1 }
                    guard differences.count == 1, let (observed, target) = differences.first,
                          let distance = Self.fuzzyDistance(observed, target) else { return nil }
                    return (candidate.entry, distance)
                }.sorted { $0.1 < $1.1 }
                guard let (entry, distance) = ranked.first,
                      ranked.dropFirst().first?.1 != distance else { continue }
                candidates.append((Hit(entry: entry, range: range), distance))
                claimed.append(range)
            }
        }

        // Only fuzzy evidence uses the joint list. Exact classifications were computed separately.
        let list = exact + candidates.map(\.hit)
        return candidates.compactMap { candidate in
            let hit = candidate.hit
            if let context = Self.linkedClaim(
                for: hit, hits: list, predicates: predicates, in: source, allowsUnknownItem: false
            ) {
                return (hit, candidate.distance, context)
            }
            if ingredients, predicates.isEmpty, !hit.entry.isCategory,
               !Self.needsExceptionReview(hit.entry, in: text),
               Self.isWholeIngredient(hit.range, in: source) {
                return (hit, candidate.distance, .contains)
            }
            return nil
        }
    }

    private static func isWholeIngredient(_ range: NSRange, in source: NSString) -> Bool {
        let before = source.substring(to: range.location).components(separatedBy: ",").last ?? ""
        let after = source.substring(from: NSMaxRange(range)).components(separatedBy: ",").first ?? ""
        return (before + after).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func fuzzyDistance(_ observed: String, _ target: String) -> Int? {
        let length = min(observed.count, target.count)
        guard length >= 5, observed.first == target.first else { return nil }
        // Short words only get a second edit when both ends strongly agree.
        let limit = length >= 8 || observed.suffix(3) == target.suffix(3) ? 2 : 1
        guard abs(observed.count - target.count) <= limit else { return nil }
        let distance = levenshtein(observed, target, limit: limit)
        return (1...limit).contains(distance) ? distance : nil
    }

    private static func levenshtein(_ lhs: String, _ rhs: String, limit: Int) -> Int {
        let right = Array(rhs)
        var previous = Array(0...right.count)
        var current = previous
        for (row, character) in lhs.enumerated() {
            current[0] = row + 1
            for (column, other) in right.enumerated() {
                current[column + 1] = min(previous[column + 1] + 1, current[column] + 1,
                                          previous[column] + (character == other ? 0 : 1))
            }
            if !current.contains(where: { $0 <= limit }) { return limit + 1 }
            swap(&previous, &current)
        }
        return previous[right.count]
    }

    private static func needsExceptionReview(_ entry: Entry, in text: String) -> Bool {
        let pattern: String
        switch entry.groupID {
        case "gluten-cereals": pattern = #"\b(?:glukoz|glikoz|maltodekstrin|distilat|distile)\b"#
        case "soybeans": pattern = #"\b(?:yagi|yag|rafine|tokoferol|sterol|stanol)\b"#
        case "milk", "tree-nuts": pattern = #"\b(?:distilat|distile)\b"#
        default: return false
        }
        return !matches(pattern, in: text).isEmpty
    }

    private static func sulfiteThreshold(in text: String) -> SulfiteThreshold {
        let ready = #"\b(?:tuketime hazir|uretici talimat(?:ina|larina) gore hazirlanmis)\b"#
        let amount = #"\btoplam so[2₂][ \t]*(?::|=)?[ \t]*([0-9]+(?:[.,][0-9]+)?)[ \t]*mg[ \t]*/[ \t]*(?:kg|l)\b[ \t)]*$"#
        let measurements = matches(amount, in: text)
        guard !matches(ready, in: text).isEmpty, measurements.count == 1,
              matches(#"\b(?:en fazla|en az|yaklasik|kadar|asmaz|gecmez|sinir|limit|ornegin|varsayilan|olabilir|icerebilir)\b|[<>≤≥~]"#, in: text).isEmpty,
              let match = measurements.first, let range = Range(match.range(at: 1), in: text),
              let value = Double(text[range].replacingOccurrences(of: ",", with: ".")) else {
            return .unresolved
        }
        return value > 10 ? .exceeded : .atOrBelow
    }

    private static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }
}
