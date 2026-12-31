import Foundation
import Wurda

/// Precomputed index mapping each `(scriptId, runeChar)` to matching inscriptions,
/// built once off the main thread from `wurda.inscriptions()`.
public struct RuneInscriptionIndex: Sendable {
    public static let empty = RuneInscriptionIndex(
        inscriptionIDsByScriptAndRune: [:],
        totalCountByScript: [:],
        signCountsByInscriptionID: [:]
    )

    /// Excluded from the three rune-page examples while remaining in "Show all" and the list.
    private static let excludedFromExamples: Set<String> = ["n-b39"]

    /// Small curated priority list so representative finds lead when automated
    /// ranking would pick a less clear example (e.g. Ög 136 Rök stone for short-twig).
    private static let curatedPriority: [String: [String]] = [
        "yf-st.madr": ["og-136"],
        "yf-st.fe": ["og-136"],
        "yf-st.ur": ["og-136"],
        "yf-st.thurs": ["og-136"],
        "yf-st.ass": ["og-136"],
        "yf-st.reid": ["og-136"],
        "yf-st.kaun": ["og-136"],
        "yf-st.hagall": ["og-136"],
        "yf-st.naudr": ["og-136"],
        "yf-st.iss": ["og-136"],
        "yf-st.ar": ["og-136"],
        "yf-st.sol": ["og-136"],
        "yf-st.tyr": ["og-136"],
        "yf-st.bjork": ["og-136"],
        "yf-st.logr": ["og-136"],
        "yf-st.yr": ["og-136"],
    ]

    public let inscriptionIDsByScriptAndRune: [String: [String: [String]]]
    public let totalCountByScript: [String: Int]
    public let signCountsByInscriptionID: [String: Int]

    public init(
        inscriptionIDsByScriptAndRune: [String: [String: [String]]],
        totalCountByScript: [String: Int],
        signCountsByInscriptionID: [String: Int]
    ) {
        self.inscriptionIDsByScriptAndRune = inscriptionIDsByScriptAndRune
        self.totalCountByScript = totalCountByScript
        self.signCountsByInscriptionID = signCountsByInscriptionID
    }

    public func inscriptionIDs(scriptId: String, runeChar: String) -> [String] {
        guard !runeChar.isEmpty else { return [] }
        let key = normalizedRuneKey(runeChar, scriptId: scriptId)
        return inscriptionIDsByScriptAndRune[scriptId]?[key] ?? []
    }

    public func count(scriptId: String, runeChar: String) -> Int {
        inscriptionIDs(scriptId: scriptId, runeChar: runeChar).count
    }

    public func totalInScript(_ scriptId: String) -> Int {
        totalCountByScript[scriptId] ?? 0
    }

    public func rankedExamples(
        for block: RuneBlock,
        limit: Int = 3,
        inscriptionsById: [String: IndexedInscription]
    ) -> [IndexedInscription] {
        guard let runeChar = block.char, !runeChar.isEmpty else { return [] }
        let ids = inscriptionIDs(scriptId: block.scriptId, runeChar: runeChar)
        guard !ids.isEmpty else { return [] }
        let curated = Self.curatedPriority[block.letterId] ?? []
        let curatedRank: [String: Int] = Dictionary(uniqueKeysWithValues: curated.enumerated().map { ($1, $0) })

        let items = ids
            .filter { !Self.excludedFromExamples.contains($0) }
            .compactMap { inscriptionsById[$0] }
        let sorted = items.sorted { a, b in
            let ca = curatedRank[a.id] ?? Int.max
            let cb = curatedRank[b.id] ?? Int.max
            if ca != cb { return ca < cb }

            if a.hasPhoto != b.hasPhoto { return a.hasPhoto && !b.hasPhoto }

            let aDamaged = Self.isDamaged(a.summary.runes)
            let bDamaged = Self.isDamaged(b.summary.runes)
            if aDamaged != bDamaged { return !aDamaged && bDamaged }

            let aHasDash = Self.hasDash(a.summary.runes)
            let bHasDash = Self.hasDash(b.summary.runes)
            if aHasDash != bHasDash { return !aHasDash && bHasDash }

            let aFewParens = Self.openParenthesisCount(a.summary.runes) <= 2
            let bFewParens = Self.openParenthesisCount(b.summary.runes) <= 2
            if aFewParens != bFewParens { return aFewParens && !bFewParens }

            let aLen = signCountsByInscriptionID[a.id] ?? Self.countRunicSigns(in: a.summary.runes ?? "")
            let bLen = signCountsByInscriptionID[b.id] ?? Self.countRunicSigns(in: b.summary.runes ?? "")
            let aGoodLen = (10...60).contains(aLen)
            let bGoodLen = (10...60).contains(bLen)
            if aGoodLen != bGoodLen { return aGoodLen && !bGoodLen }

            let aDist = abs(aLen - 30)
            let bDist = abs(bLen - 30)
            if aDist != bDist { return aDist < bDist }
            return a.id < b.id
        }
        return Array(sorted.prefix(limit))
    }

    public static func scripts(for corpus: String, runeVariant: [String]?) -> [String] {
        if let variants = runeVariant, !variants.isEmpty {
            var result: [String] = []
            for raw in variants {
                let v = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let script: String?
                if v.contains("long-branch") || v.contains("long_branch") || v == "long" {
                    script = "younger-futhark.long-branch"
                } else if v.contains("short-twig") || v.contains("short_twig") || v == "short" {
                    script = "younger-futhark.short-twig"
                } else if v.contains("staveless") {
                    script = "younger-futhark.staveless"
                } else {
                    script = nil
                }
                if let script, !result.contains(script) {
                    result.append(script)
                }
            }
            if !result.isEmpty {
                return result
            }
        }

        switch corpus {
        case "old-english":
            return ["anglo-frisian-futhorc"]
        case "medieval", "gotland-medieval":
            return ["medieval-runes"]
        case "viking-age":
            return ["younger-futhark.long-branch"]
        case "scandinavia", "continental":
            return ["elder-futhark"]
        default:
            return []
        }
    }

    /// Extracts distinct runic characters from `text`.
    /// Reads signs inside `[ ]` and `( )`, and skips anything inside `< >` or `{ }`.
    public static func extractRunes(from text: String, isStaveless: Bool = false) -> (distinct: Set<Character>, count: Int) {
        var distinct = Set<Character>()
        var count = 0
        var angleDepth = 0
        var braceDepth = 0

        let source = isStaveless ? StavelessFont.displayText(text) : text
        for scalar in source.unicodeScalars {
            if scalar == BindruneHelper.zwjScalar {
                continue
            }
            if scalar == "<" {
                angleDepth += 1
                continue
            } else if scalar == ">" {
                angleDepth = max(0, angleDepth - 1)
                continue
            } else if scalar == "{" {
                braceDepth += 1
                continue
            } else if scalar == "}" {
                braceDepth = max(0, braceDepth - 1)
                continue
            }
            guard angleDepth == 0, braceDepth == 0 else { continue }
            let ch = Character(scalar)
            if isRunicSign(ch) {
                distinct.insert(ch)
                count += 1
            }
        }
        return (distinct, count)
    }

    public static func isRunicSign(_ ch: Character) -> Bool {
        guard let scalar = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else {
            return false
        }
        let v = scalar.value
        // Exclude punctuation dividers (᛫ U+16EB, ᛬ U+16EC, ᛭ U+16ED).
        if (0x16EB...0x16ED).contains(v) {
            return false
        }
        return (0x16A0...0x16F8).contains(v)
    }

    public static func isDamaged(_ runes: String?) -> Bool {
        guard let runes else { return true }
        return runes.contains("…") || runes.contains("...")
    }

    public static func hasDash(_ runes: String?) -> Bool {
        guard let runes else { return true }
        return runes.contains("-")
    }

    public static func openParenthesisCount(_ runes: String?) -> Int {
        guard let runes else { return Int.max }
        return runes.reduce(0) { $0 + ($1 == "(" ? 1 : 0) }
    }

    public static func countRunicSigns(in runes: String) -> Int {
        extractRunes(from: runes).count
    }

    public static func build(from items: [IndexedInscription]) -> RuneInscriptionIndex {
        // Compute sort metadata and extract runes once per inscription, then sort
        // the inscription array once so every (scriptId, runeChar) bucket is built
        // already ordered in a single linear pass.
        struct PreparedEntry {
            let item: IndexedInscription
            let scripts: [String]
            let isDamaged: Bool
            let hasDash: Bool
            let hasAtMostTwoOpenParens: Bool
            let signCount: Int
            let isGoodLen: Bool
            let normalDistinct: Set<Character>
        }

        var signCounts: [String: Int] = [:]
        signCounts.reserveCapacity(items.count)
        var prepared: [PreparedEntry] = []
        prepared.reserveCapacity(items.count)
        var totals: [String: Int] = [:]

        for item in items {
            let scripts = Self.scripts(for: item.corpus, runeVariant: item.summary.runeVariant)
            guard !scripts.isEmpty else { continue }
            for scriptId in scripts {
                totals[scriptId, default: 0] += 1
            }

            guard let runes = item.summary.runes, !runes.isEmpty else { continue }
            let extracted = Self.extractRunes(from: runes, isStaveless: false)
            signCounts[item.id] = extracted.count
            let damaged = Self.isDamaged(runes)
            prepared.append(
                PreparedEntry(
                    item: item,
                    scripts: scripts,
                    isDamaged: damaged,
                    hasDash: Self.hasDash(runes),
                    hasAtMostTwoOpenParens: Self.openParenthesisCount(runes) <= 2,
                    signCount: extracted.count,
                    isGoodLen: (10...60).contains(extracted.count),
                    normalDistinct: extracted.distinct
                )
            )
        }

        prepared.sort { a, b in
            if a.item.hasPhoto != b.item.hasPhoto { return a.item.hasPhoto && !b.item.hasPhoto }
            if a.isDamaged != b.isDamaged { return !a.isDamaged && b.isDamaged }
            if a.hasDash != b.hasDash { return !a.hasDash && b.hasDash }
            if a.hasAtMostTwoOpenParens != b.hasAtMostTwoOpenParens {
                return a.hasAtMostTwoOpenParens && !b.hasAtMostTwoOpenParens
            }
            if a.isGoodLen != b.isGoodLen { return a.isGoodLen && !b.isGoodLen }
            let aDist = abs(a.signCount - 30)
            let bDist = abs(b.signCount - 30)
            if aDist != bDist { return aDist < bDist }
            return a.item.id < b.item.id
        }

        var map: [String: [String: [String]]] = [:]
        for entry in prepared {
            var stavelessDistinct: Set<Character>?
            for scriptId in entry.scripts {
                let chars: Set<Character>
                if StavelessFont.isStavelessScript(scriptId) {
                    if stavelessDistinct == nil {
                        stavelessDistinct = Self.extractRunes(
                            from: entry.item.summary.runes ?? "",
                            isStaveless: true
                        ).distinct
                    }
                    chars = stavelessDistinct ?? []
                } else {
                    chars = entry.normalDistinct
                }
                for ch in chars {
                    map[scriptId, default: [:]][String(ch), default: []].append(entry.item.id)
                }
            }
        }

        return RuneInscriptionIndex(
            inscriptionIDsByScriptAndRune: map,
            totalCountByScript: totals,
            signCountsByInscriptionID: signCounts
        )
    }

    private func normalizedRuneKey(_ runeChar: String, scriptId: String) -> String {
        StavelessFont.isStavelessScript(scriptId) ? StavelessFont.displayText(runeChar) : runeChar
    }
}

/// Pure-Foundation helper producing a single-line rune snippet starting early
/// enough that the target rune is visible, with target rune spans marked for highlighting.
public enum RuneSnippetFormatter {
    public struct Segment: Equatable, Sendable {
        public let text: String
        public let isHighlighted: Bool

        public init(text: String, isHighlighted: Bool) {
            self.text = text
            self.isHighlighted = isHighlighted
        }
    }

    public static func segments(
        runes: String,
        targetChar: String,
        isStaveless: Bool,
        maxVisibleChars: Int = 34
    ) -> [Segment] {
        let display = isStaveless ? StavelessFont.displayText(runes) : runes
        let targetDisplay = isStaveless ? StavelessFont.displayText(targetChar) : targetChar
        guard let targetScalar = targetDisplay.unicodeScalars.first(where: { $0 != BindruneHelper.zwjScalar }) else {
            return [Segment(text: display, isHighlighted: false)]
        }

        // Split into indivisible display units so a bindrune (R1+ZWJ+R2[+...]) is never cut in half.
        var units: [String] = []
        for run in BindruneHelper.splitRuns(display) {
            switch run.kind {
            case .bindrune:
                units.append(run.text)
            case .text:
                for scalar in run.text.unicodeScalars {
                    units.append(String(scalar))
                }
            }
        }

        // Find first occurrence of `targetScalar` outside `< >` and `{ }`.
        var angleDepth = 0
        var braceDepth = 0
        var firstMatchOffset: Int?
        for (idx, unit) in units.enumerated() {
            if unit == "<" { angleDepth += 1; continue }
            if unit == ">" { angleDepth = max(0, angleDepth - 1); continue }
            if unit == "{" { braceDepth += 1; continue }
            if unit == "}" { braceDepth = max(0, braceDepth - 1); continue }
            if angleDepth == 0 && braceDepth == 0 && unit.unicodeScalars.contains(targetScalar) {
                firstMatchOffset = idx
                break
            }
        }

        let snippetUnits: [String]
        if let firstMatchOffset, firstMatchOffset > maxVisibleChars / 2 {
            var trimIdx = max(0, firstMatchOffset - 10)
            if let prevSpace = units[..<trimIdx].lastIndex(where: { $0.unicodeScalars.allSatisfy({ $0.properties.isWhitespace }) }) {
                let candidate = prevSpace + 1
                if (firstMatchOffset - candidate) <= maxVisibleChars / 2 {
                    trimIdx = candidate
                }
            }
            snippetUnits = ["…"] + Array(units[trimIdx...])
        } else {
            snippetUnits = units
        }

        var result: [Segment] = []
        var buffer = ""
        var currentHighlight = false
        angleDepth = 0
        braceDepth = 0

        for unit in snippetUnits {
            var highlight = false
            if unit == "<" {
                angleDepth += 1
            } else if unit == ">" {
                angleDepth = max(0, angleDepth - 1)
            } else if unit == "{" {
                braceDepth += 1
            } else if unit == "}" {
                braceDepth = max(0, braceDepth - 1)
            } else if angleDepth == 0 && braceDepth == 0 && unit.unicodeScalars.contains(targetScalar) {
                highlight = true
            }

            if !buffer.isEmpty && highlight != currentHighlight {
                result.append(Segment(text: buffer, isHighlighted: currentHighlight))
                buffer = ""
            }
            currentHighlight = highlight
            buffer.append(unit)
        }
        if !buffer.isEmpty {
            result.append(Segment(text: buffer, isHighlighted: currentHighlight))
        }
        return result
    }
}
