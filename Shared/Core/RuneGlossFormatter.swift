import Foundation

/// Removes editorial uncertainty/dispute labels from rune glosses without
/// altering any other text in the upstream rune-lore data.
public enum RuneGlossFormatter {
    /// Exact substrings to remove, ordered longest-first so shorter suffixes
    /// never leave stray fragments behind.
    public static let removedLabels: [String] = [
        " (disputed across poems)",
        " (compound eolhsecg, disputed form)",
        "; reconstructed form and original vowel/consonant value disputed",
        "; etymology debated",
        " (homonym, disputed)",
        " (disputed)",
    ]

    public static func clean(_ gloss: String?) -> String? {
        guard let gloss else { return nil }
        var result = gloss
        for label in removedLabels {
            result = result.replacingOccurrences(of: label, with: "")
        }
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public static func scriptSourceLabel(for sourceId: String) -> String {
        switch sourceId {
        case "rundata": return "Samnordisk runtextdatabas (Rundata 3.1)"
        case "unicode-runic": return "Unicode Runic block"
        case "unicode-l2-24-129": return "Unicode L2/24-129"
        case "babelstone-staveless": return "BabelStone Runic Staveless v3.002 (OFL 1.1)"
        case "wikipedia-elder-futhark": return "Wikipedia (Elder Futhark)"
        case "wikipedia-younger-futhark": return "Wikipedia (Younger Futhark)"
        case "wikipedia-anglo-saxon-runes": return "Wikipedia (Anglo-Saxon runes)"
        case "wikipedia-eihwaz": return "Wikipedia (Eihwaz)"
        default: return sourceId
        }
    }
}
