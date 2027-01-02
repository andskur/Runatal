import Foundation

/// Pure-Foundation helpers for the keyboard join key and safe ZWJ deletion.
/// Compiled into both `FutharkKeyboard` and `RunatalTests`.
enum RuneBindruneController {
    static let zwjScalar = Unicode.Scalar(0x200D)!
    static let zwjString = "\u{200D}"
    static let supportedHostContentTypeRawValue = "net.wurda.runes"

    static func hostShowsWurdaFont(contentTypeRawValue: String?) -> Bool {
        contentTypeRawValue == supportedHostContentTypeRawValue
    }

    static func joinKeyAccessibilityLabel(hostShowsWurdaFont: Bool) -> String {
        hostShowsWurdaFont ? "Join bindrune" : "Join bindrune, works only in Wurda apps"
    }

    /// Pure state model for the keyboard's bindrune join key, shared between
    /// `RuneKeyboardSurfaceView` and unit tests.
    struct JoinState: Equatable {
        private(set) var hostShowsWurdaFont: Bool = false
        private(set) var isJoinModeActive: Bool = false
        private(set) var allowedJoinRunes: Set<String> = []
        private(set) var lastKnownContext: String = ""

        var canActivateJoin: Bool {
            hostShowsWurdaFont && !allowedJoinRunes.isEmpty
        }

        var accessibilityLabel: String {
            RuneBindruneController.joinKeyAccessibilityLabel(hostShowsWurdaFont: hostShowsWurdaFont)
        }

        /// Updates context and host signal; ends join mode immediately if either disappears.
        /// Returns `true` if any visual or accessibility-relevant state changed.
        @discardableResult
        mutating func update(
            contextBeforeInput: String?,
            hostShowsWurdaFont: Bool,
            row: RuneKeyboardRow
        ) -> Bool {
            let oldHost = self.hostShowsWurdaFont
            let oldAllowed = self.allowedJoinRunes
            let oldActive = self.isJoinModeActive

            self.lastKnownContext = contextBeforeInput ?? ""
            self.hostShowsWurdaFont = hostShowsWurdaFont
            self.allowedJoinRunes = RuneBindruneController.allowedNextRunes(after: lastKnownContext, in: row)
            if !canActivateJoin {
                self.isJoinModeActive = false
            }

            return oldHost != self.hostShowsWurdaFont
                || oldAllowed != self.allowedJoinRunes
                || oldActive != self.isJoinModeActive
        }

        @discardableResult
        mutating func setJoinModeActive(_ active: Bool) -> Bool {
            let next = active && canActivateJoin
            guard next != isJoinModeActive else { return false }
            isJoinModeActive = next
            return true
        }

        mutating func endJoinMode() {
            isJoinModeActive = false
        }
    }

    /// Matches Unicode runic letters excluding punctuation dividers (`U+16EB`–`U+16ED`).
    static func isRuneLetter(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        return (0x16A0...0x16EA).contains(v) || (0x16EE...0x16F8).contains(v)
    }

    /// Walks backwards from the end of `contextBeforeInput` collecting a contiguous
    /// chain of runic letters joined by `U+200D`, returning the plain runes without ZWJ.
    /// Returns `""` if the last scalar is not a runic letter (including stray ZWJ, space,
    /// divider, punctuation, or Latin letter).
    static func trailingRuneChain(in contextBeforeInput: String?) -> String {
        guard let contextBeforeInput, !contextBeforeInput.isEmpty else { return "" }
        let scalars = Array(contextBeforeInput.unicodeScalars)
        guard let last = scalars.last, isRuneLetter(last) else { return "" }

        var collected: [Unicode.Scalar] = [last]
        var idx = scalars.count - 1
        while idx >= 2, scalars[idx - 1] == zwjScalar, isRuneLetter(scalars[idx - 2]) {
            collected.append(scalars[idx - 2])
            idx -= 2
        }
        return String(String.UnicodeScalarView(collected.reversed()))
    }

    /// Returns the set of single-rune strings that can extend the trailing rune chain
    /// in `contextBeforeInput` to form a drawn bindrune in `row`.
    static func allowedNextRunes(after contextBeforeInput: String?, in row: RuneKeyboardRow) -> Set<String> {
        guard row != .angloSaxon else { return [] }
        let prefix = trailingRuneChain(in: contextBeforeInput)
        guard !prefix.isEmpty else { return [] }

        let prefixScalars = Array(prefix.unicodeScalars)
        let targetCount = prefixScalars.count + 1
        var allowed = Set<String>()

        for combo in RuneBindruneTables.drawnCombinations(for: row) {
            let comboScalars = Array(combo.unicodeScalars)
            guard comboScalars.count == targetCount else { continue }
            var matches = true
            for i in 0..<prefixScalars.count where comboScalars[i] != prefixScalars[i] {
                matches = false
                break
            }
            if matches {
                allowed.insert(String(comboScalars[targetCount - 1]))
            }
        }
        return allowed
    }

    static func canJoinKey(_ key: RuneKey, allowed: Set<String>) -> Bool {
        if allowed.contains(key.rune) {
            return true
        }
        return key.alternates.contains(where: { allowed.contains($0) })
    }

    static func canJoinGlyph(_ glyph: String, allowed: Set<String>) -> Bool {
        allowed.contains(glyph)
    }

    /// Deletes the last rune together with any preceding `U+200D` joiner, ensuring a
    /// dangling joiner never remains at the end of the text regardless of whether the
    /// host app deletes by Unicode scalar or by UAX #29 extended grapheme cluster.
    static func performDelete(
        readContext: () -> String?,
        deleteBackward: () -> Void,
        insertText: (String) -> Void
    ) {
        deleteBackward()

        var iterations = 0
        var after1 = readContext() ?? ""
        while after1.unicodeScalars.last == zwjScalar && iterations < 8 {
            iterations += 1
            let withoutZWJ = Array(after1.unicodeScalars.dropLast())
            let precedingScalar = withoutZWJ.last

            deleteBackward()
            let after2 = readContext() ?? ""
            if after2 == after1 {
                break
            }

            // If the host removed the entire [precedingScalar, U+200D] grapheme cluster,
            // restore `precedingScalar` so only the trailing joiner is deleted.
            if let prev = precedingScalar, after2.unicodeScalars.count < withoutZWJ.count {
                insertText(String(prev))
                after1 = readContext() ?? ""
            } else {
                after1 = after2
            }
        }
    }
}
