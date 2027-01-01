import Foundation
import Wurda

/// Scalar-safe bindrune helpers shared across Runatal's core and views.
/// Always operates on `unicodeScalars` because Swift treats `R1 + U+200D + R2`
/// as a single extended grapheme cluster or splits it inconsistently across ops.
public enum BindruneHelper {
    public static let zwjScalar = Unicode.Scalar(0x200D)!
    public static let zwjString = "\u{200D}"

    public static let copyNotice = "Other programs show the runes one by one unless they use our font."
    public static let toggleHint = "Joins only pairs that occur in finds of that time."

    public struct TextRun: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            case text
            case bindrune
        }

        public let kind: Kind
        public let text: String

        public init(kind: Kind, text: String) {
            self.kind = kind
            self.text = text
        }
    }

    public struct Note: Equatable, Sendable {
        public let sign: String
        public let heading: String
        public let body: String

        public init(sign: String, heading: String, body: String) {
            self.sign = sign
            self.heading = heading
            self.body = body
        }
    }

    /// Matches Unicode runic letters excluding punctuation dividers (`U+16EB`–`U+16ED`).
    public static func isRuneScalar(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        return (0x16A0...0x16EA).contains(v) || (0x16EE...0x16F8).contains(v)
    }

    /// A stretch of text that is either all runic signs or has none.
    public struct ScriptRun: Equatable, Sendable {
        public let text: String
        public let isRunic: Bool

        public init(text: String, isRunic: Bool) {
            self.text = text
            self.isRunic = isRunic
        }
    }

    /// Splits a sentence into runic and other stretches, so that runes quoted inside
    /// it can use the rune font. A joiner stays with the runes around it.
    public static func scriptRuns(_ text: String) -> [ScriptRun] {
        var runs: [ScriptRun] = []
        var buffer = String.UnicodeScalarView()
        var bufferIsRunic = false
        for scalar in text.unicodeScalars {
            let isRunic = (0x16A0...0x16FF).contains(scalar.value)
                || (scalar == zwjScalar && bufferIsRunic)
            if isRunic != bufferIsRunic && !buffer.isEmpty {
                runs.append(ScriptRun(text: String(buffer), isRunic: bufferIsRunic))
                buffer = String.UnicodeScalarView()
            }
            bufferIsRunic = isRunic
            buffer.append(scalar)
        }
        if !buffer.isEmpty {
            runs.append(ScriptRun(text: String(buffer), isRunic: bufferIsRunic))
        }
        return runs
    }

    public static func hasBindrune(_ text: String) -> Bool {
        text.unicodeScalars.contains(zwjScalar)
    }

    public static func stripZWJ(_ text: String) -> String {
        guard text.unicodeScalars.contains(zwjScalar) else { return text }
        var out = String.UnicodeScalarView()
        out.reserveCapacity(text.unicodeScalars.count)
        for s in text.unicodeScalars where s != zwjScalar {
            out.append(s)
        }
        return String(out)
    }

    /// Splits `text` into contiguous plain runs and indivisible bindrune runs
    /// (`R1 + U+200D + R2 [+ U+200D + R3 ...]`).
    public static func splitRuns(_ text: String) -> [TextRun] {
        guard text.unicodeScalars.contains(zwjScalar) else {
            return text.isEmpty ? [] : [TextRun(kind: .text, text: text)]
        }

        let scalars = Array(text.unicodeScalars)
        var runs: [TextRun] = []
        var plain: [Unicode.Scalar] = []

        func flushPlain() {
            if !plain.isEmpty {
                runs.append(TextRun(kind: .text, text: String(String.UnicodeScalarView(plain))))
                plain.removeAll(keepingCapacity: true)
            }
        }

        var i = 0
        while i < scalars.count {
            if isRuneScalar(scalars[i]),
               i + 2 < scalars.count,
               scalars[i + 1] == zwjScalar,
               isRuneScalar(scalars[i + 2]) {
                flushPlain()
                var cluster: [Unicode.Scalar] = [scalars[i], scalars[i + 1], scalars[i + 2]]
                i += 3
                while i + 1 < scalars.count,
                      scalars[i] == zwjScalar,
                      isRuneScalar(scalars[i + 1]) {
                    cluster.append(scalars[i])
                    cluster.append(scalars[i + 1])
                    i += 2
                }
                runs.append(TextRun(kind: .bindrune, text: String(String.UnicodeScalarView(cluster))))
            } else {
                plain.append(scalars[i])
                i += 1
            }
        }
        flushPlain()
        return runs
    }

    /// Whether the engine offers bindrune writing for `scriptId`.
    public static func supportsBindrunes(scriptId: String) -> Bool {
        switch scriptId {
        case "elder-futhark",
             "younger-futhark",
             "younger-futhark.long-branch",
             "younger-futhark.short-twig",
             "medieval-runes":
            return true
        default:
            return false
        }
    }

    /// Maps an inscription's corpus and rune variant to the engine's bindrune list script ID.
    /// Returns `nil` for staveless and Anglo-Saxon finds.
    public static func scriptIdForBindrunes(corpus: String, runeVariant: [String]?) -> String? {
        if let variants = runeVariant, variants.contains(where: { $0.lowercased().contains("staveless") }) {
            return nil
        }
        switch corpus {
        case "scandinavia", "continental":
            return "elder-futhark"
        case "viking-age":
            return "younger-futhark"
        case "medieval", "gotland-medieval":
            return "medieval-runes"
        default:
            return nil
        }
    }

    /// Formats the note card shown when a user activates a bindrune on an inscription page.
    public static func formatNote(raw: String, combinations: [BindruneCombination]?) -> Note {
        let plainKey = stripZWJ(raw)
        let runeParts = raw.unicodeScalars
            .split(separator: zwjScalar, omittingEmptySubsequences: true)
            .map { String($0) }

        if let match = combinations?.first(where: { $0.runes == plainKey }), match.drawn {
            let runeExpr = runeParts.joined(separator: " + ")
            let letterChars = match.letters.map { String($0) }
            let body: String
            if letterChars.count == 2 {
                body = "\(runeExpr), \(letterChars[0]) and \(letterChars[1]) on one stave"
            } else if letterChars.count > 2 {
                let head = letterChars.dropLast().joined(separator: ", ")
                body = "\(runeExpr), \(head) and \(letterChars.last!) on one stave"
            } else {
                body = "\(runeExpr), \(match.letters) on one stave"
            }
            return Note(sign: raw, heading: "Bindrune", body: body)
        }

        return Note(
            sign: raw,
            heading: "Bindrune",
            body: "The carver joined these runes. Our font has no shape for them yet."
        )
    }
}
