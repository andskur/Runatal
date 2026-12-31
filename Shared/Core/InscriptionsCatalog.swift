import Foundation
import Wurda

/// Age groupings matching `wurda-web/src/lib/inscriptionsFilter.ts`.
public enum InscriptionAgeFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case early
    case viking
    case medieval
    case angloSaxon

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All"
        case .early: return "Early"
        case .viking: return "Viking Age"
        case .medieval: return "Medieval"
        case .angloSaxon: return "Anglo-Saxon"
        }
    }

    public static func age(forCorpus corpus: String) -> InscriptionAgeFilter? {
        switch corpus {
        case "scandinavia", "continental":
            return .early
        case "viking-age":
            return .viking
        case "medieval", "gotland-medieval":
            return .medieval
        case "old-english":
            return .angloSaxon
        default:
            return nil
        }
    }
}

/// Region groupings matching `wurda-web/src/lib/inscriptionsFilter.ts`.
public enum InscriptionRegionFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case sweden
    case denmark
    case norway
    case britishIsles
    case northAtlantic
    case germany
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All regions"
        case .sweden: return "Sweden"
        case .denmark: return "Denmark"
        case .norway: return "Norway"
        case .britishIsles: return "British Isles"
        case .northAtlantic: return "North Atlantic"
        case .germany: return "Germany and neighbours"
        case .other: return "Elsewhere or not known"
        }
    }

    public static func region(corpus: String, countryCode: String?) -> InscriptionRegionFilter {
        if corpus == "continental" {
            return .germany
        }
        let code = countryCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        switch code {
        case "SE": return .sweden
        case "DK": return .denmark
        case "NO": return .norway
        case "GB", "IE", "IM": return .britishIsles
        case "IS", "GL", "FO": return .northAtlantic
        case "DE", "NL", "FR": return .germany
        default: return .other
        }
    }
}

/// Display formatting ported from `wurda-web/src/lib/inscriptionsFormat.ts`.
public enum InscriptionsFormatting {
    private static let englishLocale = Locale(identifier: "en_US")

    private static let countryNames: [String: String] = [
        "BY": "Belarus",
        "DE": "Germany",
        "DK": "Denmark",
        "EE": "Estonia",
        "FI": "Finland",
        "FO": "Faroe Islands",
        "FR": "France",
        "GB": "United Kingdom",
        "GL": "Greenland",
        "IE": "Ireland",
        "IM": "Isle of Man",
        "IS": "Iceland",
        "IT": "Italy",
        "LV": "Latvia",
        "NL": "Netherlands",
        "NO": "Norway",
        "PL": "Poland",
        "RU": "Russia",
        "SE": "Sweden",
        "TR": "Turkey",
        "UA": "Ukraine",
    ]

    private static let swedishProvinces: [String: String] = [
        "Bo": "Bohuslän",
        "D": "Dalarna",
        "Ds": "Dalsland",
        "G": "Gotland",
        "Gs": "Gästrikland",
        "Hr": "Härjedalen",
        "Hs": "Hälsingland",
        "J": "Jämtland",
        "Lp": "Lappland",
        "M": "Medelpad",
        "Nä": "Närke",
        "Sm": "Småland",
        "Sö": "Södermanland",
        "U": "Uppland",
        "Vg": "Västergötland",
        "Vr": "Värmland",
        "Vs": "Västmanland",
        "Ån": "Ångermanland",
        "Ög": "Östergötland",
        "Öl": "Öland",
    ]

    private static let swedishDatingReplacements: [(String, String)] = [
        ("ej yngre än mitten av ", "not later than the middle of the "),
        ("utom D som är M troligen ", "except D, which is medieval, probably "),
        ("går ej att tidfästa närmare", "cannot be dated more closely"),
        ("ev. sen efterbildning av runsten", "possibly late imitation of a runestone"),
        ("funnet i ett 1300-talslager", "found in a 1300s layer"),
        ("eller något tidigare", "or somewhat earlier"),
        ("eller något senare", "or somewhat later"),
        ("eller lite senare", "or slightly later"),
        ("eller strax efter", "or shortly after"),
        ("eller ngt äldre", "or somewhat older"),
        ("eller ännu yngre", "or even younger"),
        ("eller möjligen M", "or possibly medieval"),
        ("Eller från nyare tid?", "Or from modern times?"),
        ("eller senare", "or later"),
        ("eller sentida", "or post-medieval"),
        ("senare delen av ", "later part of the "),
        ("första delen av ", "first part of the "),
        ("arkeologisk datering", "archaeological dating"),
        ("konsthistorisk datering", "art-historical dating"),
        ("numismatisk datering", "coin dating"),
        ("dendrokronologisk datering", "tree-ring dating"),
        ("dendrokronologi", "tree-ring dating"),
        ("dendrokr.", "tree-ring dating"),
        ("typologisk datering", "typological dating"),
        ("stratigr.", "stratigraphic"),
        ("stratig.", "stratigraphic"),
        ("runogr.", "runographic"),
        ("andra hälften av ", "second half of the "),
        ("senare hälften av ", "second half of the "),
        ("första hälften av ", "first half of the "),
        ("sista hälften av ", "second half of the "),
        ("2. hälften av ", "second half of the "),
        ("början av ", "early "),
        ("mitten av ", "mid-"),
        ("slutet av ", "late "),
        ("kristen efter-Jelling", "Christian after Jelling"),
        ("efter-Jelling", "after Jelling"),
        ("efter-jelling", "after Jelling"),
        ("för-Jelling", "pre-Jelling"),
        ("inte före ", "not before "),
        ("ej senare än", "not later than"),
        ("Ej äldre än", "not older than"),
        ("ej äldre än", "not older than"),
        ("äldre än ", "older than "),
        ("tidigast ", "earliest "),
        ("senast ", "latest "),
        ("eventuellt ", "possibly "),
        ("troligen ", "probably "),
        ("troligen", "probably"),
        ("trol. ", "probably "),
        ("möjl. ", "possibly "),
        ("ev. ", "possibly "),
        ("ev ", "possibly "),
        ("omkr. ", "ca "),
        (" el. ", " or "),
        ("strax efter ", "shortly after "),
        ("samtidig med ", "contemporary with "),
        ("hög-senmedeltid", "High to Late Middle Ages"),
        ("hög/senmedeltid", "High or Late Middle Ages"),
        ("högmedeltid", "High Middle Ages"),
        ("sen medeltid", "late Middle Ages"),
        ("tidig medeltid", "early Middle Ages"),
        ("senmedeltid", "late Middle Ages"),
        ("eftermedeltida", "post-medieval"),
        ("sen vikingatid", "late Viking Age"),
        ("tidigvikingatida", "early Viking Age"),
        ("senromansk", "late Romanesque"),
        ("romansk", "Romanesque"),
        ("renässans", "Renaissance"),
        ("övergångstid", "transitional period"),
        ("tidig oornamenterad", "early unornamented"),
        ("oornerad", "unornamented"),
        ("tidigt ", "early "),
        ("periode ", "period "),
        ("korstolen är från", "the choir stall is from"),
        ("(myntet)", "(coin)"),
        ("(runinskriften)", "(runic inscription)"),
        ("efter år ", "after "),
        ("äldre", "older"),
        ("yngre", "younger"),
        ("efter ", "after "),
        ("före ", "before "),
        ("januari", "January"),
        ("februari", "February"),
        ("mars", "March"),
        ("april", "April"),
        ("maj", "May"),
        ("juni", "June"),
        ("juli", "July"),
        ("augusti", "August"),
        ("september", "September"),
        ("oktober", "October"),
        ("november", "November"),
        ("december", "December"),
        ("eller ", "or "),
        ("ung, ", "young, "),
    ]

    private static let rundataStripMarks: Set<Character> = Set("()[]<>^|¶{}°¬")
    private static let rundataSeparators: Set<Character> = Set("·:×¤'+÷")

    public static let featuredTitles: [String: String] = [
        "n-a104": "Bø church",
        "g-88": "Kylver stone",
        "og-178": "Vadstena bracteate",
        "dr-239": "Gørlev runestone",
        "de-stol8": "Bone from Oldenburg",
        "oe-gb-52": "Thames scramasax",
    ]

    public static let proposedReadings: [String: String] = [
        "n-a104": "Guðrún",
    ]

    public static func formatCount(_ count: Int) -> String {
        count.formatted(.number.locale(englishLocale))
    }

    public static func countryName(_ code: String) -> String {
        countryNames[code] ?? code
    }

    public static func swedishProvince(fromSignum signum: String) -> String? {
        guard let prefix = signum.trimmingCharacters(in: .whitespaces).split(whereSeparator: \.isWhitespace).first else {
            return nil
        }
        return swedishProvinces[String(prefix)]
    }

    private static func isUnknownPlace(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "?" || trimmed == "?, Sverige"
    }

    private static let hundredRegex = try! NSRegularExpression(pattern: #"\bhd\b"#, options: [.caseInsensitive])
    private static let lateRegex = try! NSRegularExpression(pattern: #"(^| )s (?=[0-9])"#)
    private static let midRegex = try! NSRegularExpression(pattern: #"(^| )m (?=[0-9])"#)
    private static let earlyRegex = try! NSRegularExpression(pattern: #"(^| )b (?=[0-9])"#)
    private static let taletsMittRegex = try! NSRegularExpression(pattern: #"([0-9]+)-talets mitt\b"#)
    private static let taletRegex = try! NSRegularExpression(pattern: #"([0-9]+)-(?:talet|tal|t)\b"#)
    private static let yearRangeRegex = try! NSRegularExpression(pattern: #"([0-9])-([0-9])"#)

    private static func containsHundredAbbreviation(_ raw: String) -> Bool {
        if !raw.contains("hd") && !raw.contains("HD") && !raw.contains("Hd") {
            return false
        }
        let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        return hundredRegex.firstMatch(in: raw, range: range) != nil
    }

    public static func formatDetailFindPlace(signum: String, findPlace fp: InscriptionFindPlace) -> [String] {
        var parts: [String] = []
        if let place = fp.place, !isUnknownPlace(place) { parts.append(place) }
        if let parish = fp.parish, !isUnknownPlace(parish) { parts.append(parish) }
        if let district = fp.district, !isUnknownPlace(district) { parts.append(district) }
        if let prov = swedishProvince(fromSignum: signum), !parts.contains(where: { $0.contains(prov) }) {
            parts.append(prov)
        }
        if let country = fp.country { parts.append(countryName(country)) }
        return parts
    }

    public static func formatSummaryFindPlace(signum: String, findPlace fp: InscriptionFindPlace) -> String {
        var compact: [String] = []
        if let place = fp.place, !isUnknownPlace(place), !containsHundredAbbreviation(place) {
            compact.append(place)
        }
        if let prov = swedishProvince(fromSignum: signum) {
            if !compact.contains(where: { $0.contains(prov) }) {
                compact.append(prov)
            }
        } else if let district = fp.district, !isUnknownPlace(district), !containsHundredAbbreviation(district) {
            if !compact.contains(district) {
                compact.append(district)
            }
        }
        if let country = fp.country {
            compact.append(countryName(country))
        }
        if !compact.isEmpty {
            return compact.joined(separator: ", ")
        }
        return formatDetailFindPlace(signum: signum, findPlace: fp).joined(separator: ", ")
    }

    public static func formatDatingEn(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed.lowercased() == "undated" {
            return "Undated"
        }
        if trimmed.contains(" ; ") {
            return trimmed.components(separatedBy: " ; ").map(formatDatingClause).joined(separator: "; ")
        }
        if trimmed.hasPrefix("§") && trimmed.contains(", §") {
            return trimmed.components(separatedBy: ", ").map { part in
                if let eq = part.firstIndex(of: "=") {
                    let key = String(part[..<eq])
                    let val = String(part[part.index(after: eq)...])
                    return "\(key): \(formatDatingClause(val))"
                }
                return formatDatingClause(part)
            }.joined(separator: ", ")
        }
        return formatDatingClause(trimmed)
    }

    private static func formatDatingClause(_ clause: String) -> String {
        let s = clause.trimmingCharacters(in: .whitespacesAndNewlines)
        if s == "U eller sentida?" { return "Proto-Norse period or post-medieval?" }
        let periodLabel: String
        let rest: String
        if s.hasPrefix("U/V") {
            periodLabel = "Proto-Norse or Viking Age"
            rest = String(s.dropFirst(3))
        } else if s.hasPrefix("U?") {
            periodLabel = "Proto-Norse period?"
            rest = String(s.dropFirst(2))
        } else if s == "U" {
            return "Proto-Norse period"
        } else if s.hasPrefix("U ") {
            periodLabel = "Proto-Norse period"
            rest = String(s.dropFirst(2))
        } else if s.hasPrefix("V/M") {
            periodLabel = "Viking Age or medieval period"
            rest = String(s.dropFirst(3))
        } else if s.hasPrefix("V?") {
            periodLabel = "Viking Age?"
            rest = String(s.dropFirst(2))
        } else if s == "V" {
            return "Viking Age"
        } else if s.hasPrefix("V ") {
            periodLabel = "Viking Age"
            rest = String(s.dropFirst(2))
        } else if s.hasPrefix("M?") {
            periodLabel = "Medieval period?"
            rest = String(s.dropFirst(2))
        } else if s == "M" {
            return "Medieval period"
        } else if s.hasPrefix("M ") {
            periodLabel = "Medieval period"
            rest = String(s.dropFirst(2))
        } else if s.hasPrefix("M, ") {
            periodLabel = "Medieval period"
            rest = String(s.dropFirst(3))
        } else {
            return formatDatingRemainder(s)
        }
        let trimmedRest = rest.trimmingCharacters(in: .whitespaces)
        if trimmedRest.isEmpty { return periodLabel }
        let formatted = formatDatingRemainder(trimmedRest)
        return formatted.hasPrefix("(") ? "\(periodLabel) \(formatted)" : "\(periodLabel), \(formatted)"
    }

    private static func formatDatingRemainder(_ rest: String) -> String {
        var s = rest
            .replacingOccurrences(
                of: "föremålet är från 600-t, inskriften kan vara urnordisk eller övergångsform",
                with: "object from 600s, inscription may be Proto-Norse or transitional"
            )
            .replacingOccurrences(of: "oviss datering", with: "uncertain dating")
            .replacingOccurrences(of: "osäker datering", with: "uncertain dating")
            .replacingOccurrences(of: "något yngre än", with: "slightly younger than")
            .replacingOccurrences(of: "s 400-t - b 500-t", with: "late 400s\u{2013}early 500s")
            .replacingOccurrences(of: "m 500-t", with: "mid-500s")
            .replacingOccurrences(of: " - ca ", with: "\u{2013}ca ")
        for (sv, en) in swedishDatingReplacements {
            if s.contains(sv) {
                s = s.replacingOccurrences(of: sv, with: en)
            }
        }
        if s.contains(" ") {
            if s.contains("s ") {
                s = lateRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1late ")
            }
            if s.contains("m ") {
                s = midRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1mid-")
            }
            if s.contains("b ") {
                s = earlyRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1early ")
            }
        }
        if s.contains("-t") {
            if s.contains("-talets mitt") {
                s = taletsMittRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "mid-$1s")
            }
            s = taletRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1s")
        }
        if s.contains("-") {
            s = yearRangeRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1\u{2013}$2")
        }
        return s
    }

    public static func formatReadingLabel(_ kind: String, text: String? = nil) -> String {
        switch kind {
        case "fornspr":
            return "Normalisation (National Old Nordic)"
        case "fvn":
            return "Normalisation (Old West Norse)"
        case "english", "translation_en":
            if let text, text.trimmingCharacters(in: .whitespaces).hasPrefix("[Norska]") {
                return "Norwegian (Rundata)"
            }
            return "Translation"
        case "translation_de":
            return "Translation (German)"
        case "note_en":
            return "Note"
        case "note_de":
            return "Note (German)"
        default:
            return kind
        }
    }

    public static func cleanRundataText(_ raw: String) -> String {
        var out = String()
        out.reserveCapacity(raw.count)
        var skippingSection = false
        var lastWasSpace = true
        for ch in raw {
            if skippingSection {
                if (ch.isASCII && (ch.isLetter || ch.isNumber)) {
                    continue
                }
                skippingSection = false
                if !lastWasSpace {
                    out.append(" ")
                    lastWasSpace = true
                }
            }
            if ch == "§" {
                skippingSection = true
                continue
            }
            if rundataStripMarks.contains(ch) {
                continue
            }
            if ch.isWhitespace || rundataSeparators.contains(ch) {
                if !lastWasSpace {
                    out.append(" ")
                    lastWasSpace = true
                }
            } else {
                out.append(ch)
                lastWasSpace = false
            }
        }
        if out.last == " " {
            out.removeLast()
        }
        return out
    }

    public static func cleanSideMarkers(_ raw: String) -> String {
        var out = String()
        out.reserveCapacity(raw.count)
        var skippingSection = false
        var lastWasSpace = true
        for ch in raw {
            if skippingSection {
                if ch.isASCII && (ch.isLetter || ch.isNumber) {
                    continue
                }
                skippingSection = false
                if !lastWasSpace {
                    out.append(" ")
                    lastWasSpace = true
                }
            }
            if ch == "§" {
                skippingSection = true
                continue
            }
            if ch.isWhitespace {
                if !lastWasSpace {
                    out.append(" ")
                    lastWasSpace = true
                }
            } else {
                out.append(ch)
                lastWasSpace = false
            }
        }
        if out.last == " " {
            out.removeLast()
        }
        return out
    }

    public static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    private static let noRunesReasons: [String: String] = [
        "contains_latin_letters": "Carved in Latin letters.",
        "frisian_or_non_elder_futhark_runes": "Uses runes outside the Elder Futhark.",
        "letter_without_rune": "The reading has a letter with no known rune.",
        "no_certain_runes": "No rune is read with certainty.",
        "rune_shapes_disputed": "The rune shapes are disputed.",
    ]

    /// Formats an engine `runes_reason` code as a plain-English explanation.
    /// Wording matches `wurda-dictionary-ui` 2.0.0.
    public static func formatNoRunesReason(_ reason: String?) -> String {
        guard let trimmed = reason?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return "No readable runes."
        }
        return noRunesReasons[trimmed] ?? trimmed
    }

    public static func displayMetadataLine(
        signum: String,
        objectTypeEn: String?,
        findPlace: InscriptionFindPlace,
        datingText: String,
        lost: Bool = false
    ) -> String {
        var parts: [String] = []
        if let obj = objectTypeEn?.trimmingCharacters(in: .whitespacesAndNewlines), !obj.isEmpty {
            let formatted = capitalizedFirst(obj)
            parts.append(lost ? "\(formatted), now lost" : formatted)
        } else if lost {
            parts.append("Now lost")
        }
        let place = formatSummaryFindPlace(signum: signum, findPlace: findPlace)
        if !place.isEmpty {
            parts.append(place)
        } else if findPlace.unknownProvenance == true {
            parts.append("Unknown find place")
        }
        let dating = formatDatingEn(datingText)
        if !dating.isEmpty {
            parts.append(dating)
        }
        return parts.joined(separator: " \u{00B7} ")
    }
}

/// Quiet default drawing category for inscriptions without a bundled photo.
public enum InscriptionPlaceholderKind: String, Sendable, Equatable {
    case stone
    case woodBone
    case metal
    case other

    public var assetName: String {
        switch self {
        case .stone: return "InscriptionPlaceholderStone"
        case .woodBone: return "InscriptionPlaceholderWoodBone"
        case .metal: return "InscriptionPlaceholderMetal"
        case .other: return "InscriptionPlaceholderOther"
        }
    }

    private static func containsWord(_ text: String, _ word: String) -> Bool {
        guard !text.isEmpty, !word.isEmpty else { return false }
        if word.contains(" ") {
            return text.contains(word)
        }
        var searchStart = text.startIndex
        while let range = text.range(of: word, range: searchStart..<text.endIndex) {
            let beforeOK = range.lowerBound == text.startIndex
                || !text[text.index(before: range.lowerBound)].isLetter
            let afterOK = range.upperBound == text.endIndex
                || !text[range.upperBound].isLetter
            if beforeOK && afterOK {
                return true
            }
            searchStart = range.upperBound
        }
        return false
    }

    public static func classify(
        objectTypeEn: String?,
        materialEn: String? = nil,
        materialTypeEn: String? = nil
    ) -> InscriptionPlaceholderKind {
        let obj = (objectTypeEn ?? "").lowercased()
        let mat = (materialEn ?? "").lowercased()
        let matType = (materialTypeEn ?? "").lowercased()
        let combined = "\(obj) \(mat) \(matType)"

        // 1. Authoritative catalogue material type when available (wood/bone/metal/stone).
        if !matType.isEmpty {
            if ["wood", "bone", "antler", "horn", "ivory", "bark", "leather", "organic", "wax", "amber", "textile"].contains(where: { containsWord(matType, $0) }) {
                return .woodBone
            }
            if ["metal", "gold", "silver", "bronze", "iron", "copper", "lead", "brass", "pewter", "tin"].contains(where: { containsWord(matType, $0) }) {
                return .metal
            }
            if ["stone", "granite", "sandstone", "limestone", "soapstone", "slate", "marble", "plaster", "rock", "clay", "brick", "tile", "flint", "chalk", "jet"].contains(where: { containsWord(matType, $0) }) {
                return .stone
            }
        }

        // 2. Explicit non-metal materials or wooden structures beat metal/stone object nouns.
        if ["wood", "wooden", "bone", "antler", "horn", "ivory", "birch", "bark", "leather", "whalebone", "timber", "stave church", "stave-church"].contains(where: { containsWord(obj, $0) || containsWord(mat, $0) }) {
            return .woodBone
        }
        if ["stone", "granite", "sandstone", "limestone", "soapstone", "slate", "marble", "plaster", "masonry", "brick", "tile", "rock", "flint", "chalk"].contains(where: { containsWord(mat, $0) || containsWord(obj, $0) }) {
            return .stone
        }

        // 3. Explicit wooden shaft words (e.g. "lance shaft", "arrow shaft", "spear shaft").
        if containsWord(obj, "shaft") || containsWord(obj, "handle") || containsWord(obj, "haft") {
            return .woodBone
        }

        // 4. Metal finds (word-boundary matched so "pin" never hits "spindle whorl").
        let metalKeywords = [
            "bracteate", "coin", "brooch", "fibula", "ring", "amulet", "pendant",
            "sword", "spear", "spearhead", "lance", "lancehead", "axe", "knife", "blade",
            "scramasax", "buckle", "strap", "chape", "mount", "bell", "bronze", "silver",
            "gold", "iron", "copper", "lead", "metal", "brass", "pewter", "tin", "plate",
            "casket", "helmet", "arrow", "arrowhead", "shield", "scabbard", "pommel", "hilt",
            "needle", "pin", "bowl", "cup", "spoon", "weight", "seal", "token", "medallion",
        ]
        if metalKeywords.contains(where: { containsWord(obj, $0) })
            || ["gold", "silver", "bronze", "iron", "copper", "lead", "metal", "brass"].contains(where: { containsWord(mat, $0) }) {
            return .metal
        }

        // 5. Organic finds (wood, bone, antler, horn, ivory, birchbark).
        let organicKeywords = [
            "wood", "wooden", "stick", "staff", "bone", "antler", "horn", "ivory",
            "comb", "timber", "log", "beam", "plank", "board", "door",
            "chair", "bench", "chest", "box", "bucket", "birch", "bark", "skull",
            "rib", "tooth", "whalebone", "spindle", "whorl", "weaving",
            "tally", "cross of wood", "oar", "boat", "ship", "leather",
            "wax", "amber", "jet",
        ]
        if organicKeywords.contains(where: { containsWord(combined, $0) }) {
            return .woodBone
        }

        // 6. Stone finds.
        let stoneKeywords = [
            "stone", "runestone", "boulder", "rock", "bedrock", "cliff", "slab", "ashlar",
            "stoup", "grave", "tomb", "coffin", "sarcophagus", "font", "baptismal", "pillar",
            "wall", "plaster", "masonry", "granite", "sandstone", "limestone", "soapstone",
            "slate", "marble", "cross", "monument", "lintel", "threshold", "arch",
            "brick", "tile", "whetstone", "grindstone",
            "memorial", "cairn", "altar", "church", "fragment",
        ]
        if stoneKeywords.contains(where: { containsWord(combined, $0) }) {
            return .stone
        }

        return .other
    }
}

/// Precomputed list-row representation for fast scrolling and filtering across ~6,690 inscriptions.
public struct IndexedInscription: Identifiable, Sendable {
    public let id: String
    public let signum: String
    public let corpus: String
    public let age: InscriptionAgeFilter?
    public let region: InscriptionRegionFilter
    public let hasPhoto: Bool
    public let thumbnailURL: URL?
    public let placeholderKind: InscriptionPlaceholderKind
    public let metadataLine: String
    public let runesText: String?
    public let cleanTransliteration: String
    public let noRunesReason: String?
    public let isStaveless: Bool
    public let searchHaystack: String
    public let summary: InscriptionSummary

    public func withThumbnailURL(_ url: URL?, hasLocalPhoto: Bool? = nil) -> IndexedInscription {
        IndexedInscription(
            id: id,
            signum: signum,
            corpus: corpus,
            age: age,
            region: region,
            hasPhoto: hasLocalPhoto ?? (url != nil),
            thumbnailURL: url,
            placeholderKind: placeholderKind,
            metadataLine: metadataLine,
            runesText: runesText,
            cleanTransliteration: cleanTransliteration,
            noRunesReason: noRunesReason,
            isStaveless: isStaveless,
            searchHaystack: searchHaystack,
            summary: summary
        )
    }

    public func withPlaceholderKind(_ kind: InscriptionPlaceholderKind) -> IndexedInscription {
        IndexedInscription(
            id: id,
            signum: signum,
            corpus: corpus,
            age: age,
            region: region,
            hasPhoto: hasPhoto,
            thumbnailURL: thumbnailURL,
            placeholderKind: kind,
            metadataLine: metadataLine,
            runesText: runesText,
            cleanTransliteration: cleanTransliteration,
            noRunesReason: noRunesReason,
            isStaveless: isStaveless,
            searchHaystack: searchHaystack,
            summary: summary
        )
    }
}

/// Lightweight link target stored on rune pages pointing to inscriptions.
public struct RuneInscriptionLink: Identifiable, Sendable {
    public let id: String
    public let signum: String
    public let displayTitle: String
    public let metadataLine: String
    public let runesText: String?
    public let cleanTransliteration: String
    public let noRunesReason: String?
    public let isStaveless: Bool
}

public enum InscriptionsCatalog {
    public static func recordCorpus(for summary: InscriptionSummary) -> String {
        if let corpus = summary.corpus, !corpus.isEmpty {
            return corpus
        }
        if let db = summary.source?.database.lowercased(), db.contains("runesdb") {
            return "continental"
        }
        return "scandinavia"
    }

    public static func buildIndex(
        from summaries: [InscriptionSummary],
        firstLocalPhotoURLByID: [String: URL] = [:],
        thumbnailURLByID: [String: URL] = [:]
    ) -> [IndexedInscription] {
        let english = Locale(identifier: "en")
        let sorted = summaries.sorted { a, b in
            let cmp = a.signum.compare(
                b.signum,
                options: [.caseInsensitive, .diacriticInsensitive, .numeric],
                range: nil,
                locale: english
            )
            if cmp != .orderedSame {
                return cmp == .orderedAscending
            }
            return a.id < b.id
        }

        var items: [IndexedInscription] = []
        items.reserveCapacity(sorted.count)

        for summary in sorted {
            let corpus = recordCorpus(for: summary)
            let age = InscriptionAgeFilter.age(forCorpus: corpus)
            let region = InscriptionRegionFilter.region(corpus: corpus, countryCode: summary.findPlace.country)
            let hasLocalPhoto = firstLocalPhotoURLByID[summary.id] != nil
            let thumb = thumbnailURLByID[summary.id] ?? firstLocalPhotoURLByID[summary.id]
            let placeholderKind = InscriptionPlaceholderKind.classify(objectTypeEn: summary.objectTypeEn)
            let metadata = InscriptionsFormatting.displayMetadataLine(
                signum: summary.signum,
                objectTypeEn: summary.objectTypeEn,
                findPlace: summary.findPlace,
                datingText: summary.dating.text
            )
            let cleanTranslit = InscriptionsFormatting.cleanRundataText(summary.transliteration)
            let trimmedRunes = summary.runes?.trimmingCharacters(in: .whitespacesAndNewlines)
            let runesText = (trimmedRunes?.isEmpty == false) ? trimmedRunes : nil
            let noRunesReason = runesText == nil
                ? InscriptionsFormatting.formatNoRunesReason(summary.runesReason)
                : nil
            let isStaveless = summary.runeVariant?.contains(where: { $0.contains("staveless") }) == true

            let place = InscriptionsFormatting.formatSummaryFindPlace(signum: summary.signum, findPlace: summary.findPlace)
            var hayParts: [String] = [summary.signum, place, summary.transliteration]
            if let featured = InscriptionsFormatting.featuredTitles[summary.id] { hayParts.append(featured) }
            if let v = summary.findPlace.place, !v.isEmpty { hayParts.append(v) }
            if let v = summary.findPlace.parish, !v.isEmpty { hayParts.append(v) }
            if let v = summary.findPlace.district, !v.isEmpty { hayParts.append(v) }
            if let v = summary.findPlace.municipality, !v.isEmpty { hayParts.append(v) }
            if let v = summary.regionLabel, !v.isEmpty { hayParts.append(v) }
            if let v = summary.titleEn, !v.isEmpty { hayParts.append(v) }
            if let v = summary.titleDe, !v.isEmpty { hayParts.append(v) }
            if let v = summary.objectTypeEn, !v.isEmpty { hayParts.append(v) }
            if let v = summary.runes, !v.isEmpty { hayParts.append(BindruneHelper.stripZWJ(v)) }
            let haystack = hayParts.joined(separator: " ").lowercased()

            items.append(
                IndexedInscription(
                    id: summary.id,
                    signum: summary.signum,
                    corpus: corpus,
                    age: age,
                    region: region,
                    hasPhoto: hasLocalPhoto,
                    thumbnailURL: thumb,
                    placeholderKind: placeholderKind,
                    metadataLine: metadata,
                    runesText: runesText,
                    cleanTransliteration: cleanTranslit,
                    noRunesReason: noRunesReason,
                    isStaveless: isStaveless,
                    searchHaystack: haystack,
                    summary: summary
                )
            )
        }

        return items
    }

    public static func filter(
        _ items: [IndexedInscription],
        query: String,
        age: InscriptionAgeFilter,
        region: InscriptionRegionFilter,
        withPhotoOnly: Bool
    ) -> [IndexedInscription] {
        let q = BindruneHelper.stripZWJ(query).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if age == .all && region == .all && !withPhotoOnly && q.isEmpty {
            return items
        }
        return items.filter { item in
            if withPhotoOnly && !item.hasPhoto { return false }
            if age != .all && item.age != age { return false }
            if region != .all && item.region != region { return false }
            if !q.isEmpty && !item.searchHaystack.contains(q) { return false }
            return true
        }
    }

    public static func countByAge(_ items: [IndexedInscription]) -> [InscriptionAgeFilter: Int] {
        var counts: [InscriptionAgeFilter: Int] = [.all: items.count]
        for item in items {
            if let age = item.age {
                counts[age, default: 0] += 1
            }
        }
        return counts
    }

    /// Computes authoritative placeholder kinds from full inscription records (`materialEn` and `materialTypeEn`)
    /// so every inscription without a bundled photo shows the exact same drawing in lists and on its detail page.
    public static func placeholderOverrides(
        for items: [IndexedInscription],
        using wurda: Wurda
    ) -> [String: InscriptionPlaceholderKind] {
        var overrides: [String: InscriptionPlaceholderKind] = [:]
        for item in items where !item.hasPhoto {
            guard let detail = try? wurda.inscription(item.id) else { continue }
            let kind = InscriptionPlaceholderKind.classify(
                objectTypeEn: detail.object.objectTypeEn,
                materialEn: detail.object.materialEn,
                materialTypeEn: detail.object.materialTypeEn
            )
            if kind != item.placeholderKind {
                overrides[item.id] = kind
            }
        }
        return overrides
    }
}
