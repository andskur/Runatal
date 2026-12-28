// Adapted from wurda-dictionary-ui 1.1.0 (MIT License, Copyright (c) 2026 Wurda contributors).

import Foundation

/// Checks whether the engine produced runes for every word of an inscription
/// transliteration.
///
/// For some rune rows (such as Younger Futhark long-branch), the engine omits
/// words containing letters that row does not represent. Apps use this helper
/// to avoid displaying partial rune lines as if they were complete inscriptions.
public enum InscriptionRuneCompleteness {
    public static let incompleteNotice = "Some runes of this inscription can't be shown yet."

    public struct DisplayLine: Equatable, Sendable {
        public let text: String
        public let isRunes: Bool
        public let notice: String?

        public init(text: String, isRunes: Bool, notice: String?) {
            self.text = text
            self.isRunes = isRunes
            self.notice = notice
        }
    }

    private static let dividerCharacters: Set<Character> = [
        ":", "×", "·", "᛫", "᛬", "᛭", "÷", "•", "‧", "˙", "¤", "+", "'",
    ]

    /// Counts words in a transliteration or rune string after removing side
    /// markers (`§A`, `§B`, etc.), paragraph marks (`¶`), and bars (`|`), then
    /// splitting at whitespace and runic word dividers.
    public static func wordCount(in text: String) -> Int {
        var count = 0
        var inWord = false
        var wordHasTokenChar = false
        var skippingSection = false

        for ch in text {
            if skippingSection {
                if ch.isASCII && (ch.isLetter || ch.isNumber) {
                    continue
                }
                skippingSection = false
                if inWord {
                    if wordHasTokenChar { count += 1 }
                    inWord = false
                    wordHasTokenChar = false
                }
            }
            if ch == "§" {
                skippingSection = true
                if inWord {
                    if wordHasTokenChar { count += 1 }
                    inWord = false
                    wordHasTokenChar = false
                }
                continue
            }
            if ch == "¶" || ch == "|" || ch.isWhitespace || dividerCharacters.contains(ch) {
                if inWord {
                    if wordHasTokenChar { count += 1 }
                    inWord = false
                    wordHasTokenChar = false
                }
            } else {
                inWord = true
                if !wordHasTokenChar {
                    for scalar in ch.unicodeScalars {
                        if CharacterSet.alphanumerics.contains(scalar)
                            || (0x16A0...0x16F8).contains(scalar.value) {
                            wordHasTokenChar = true
                            break
                        }
                    }
                }
            }
        }
        if inWord && wordHasTokenChar {
            count += 1
        }
        return count
    }

    /// Returns `true` only when `runes` is non-empty and has at least as many
    /// words as `transliteration`.
    public static func isComplete(transliteration: String, runes: String?) -> Bool {
        guard let runes = runes?.trimmingCharacters(in: .whitespacesAndNewlines),
              !runes.isEmpty else {
            return false
        }
        let expected = wordCount(in: transliteration)
        if expected == 0 {
            return true
        }
        return wordCount(in: runes) >= expected
    }

    /// Returns the rune line when complete, or falls back to the transliteration
    /// paired with the standard incomplete-runes notice.
    public static func displayLine(
        transliteration: String,
        runes: String?,
        fallbackTransliteration: String? = nil
    ) -> DisplayLine {
        if isComplete(transliteration: transliteration, runes: runes),
           let runes = runes?.trimmingCharacters(in: .whitespacesAndNewlines),
           !runes.isEmpty {
            return DisplayLine(text: runes, isRunes: true, notice: nil)
        }
        let fallback = (fallbackTransliteration ?? transliteration)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return DisplayLine(
            text: fallback,
            isRunes: false,
            notice: incompleteNotice
        )
    }
}
