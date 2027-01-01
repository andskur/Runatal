import Foundation
import Wurda

public enum ReadSegment: Equatable, Sendable {
    case text(String)
    case unrecognized(Character)
}

public struct ReadSwitchSuggestion: Equatable, Sendable {
    public let label: String
    public let language: WriteLanguage
    public let oldNorseScript: OldNorseWriteScript

    public init(label: String, language: WriteLanguage, oldNorseScript: OldNorseWriteScript) {
        self.label = label
        self.language = language
        self.oldNorseScript = oldNorseScript
    }
}

public struct RunatalReadOutput: Equatable, Sendable {
    public let segments: [ReadSegment]
    public let warnings: [String]
    public let foreignMessage: String?
    public let suggestedSwitch: ReadSwitchSuggestion?

    public init(
        segments: [ReadSegment],
        warnings: [String],
        foreignMessage: String?,
        suggestedSwitch: ReadSwitchSuggestion?
    ) {
        self.segments = segments
        self.warnings = warnings
        self.foreignMessage = foreignMessage
        self.suggestedSwitch = suggestedSwitch
    }

    public var plainText: String {
        segments.map { seg in
            switch seg {
            case .text(let s): return s
            case .unrecognized(let c): return String(c)
            }
        }.joined()
    }
}

public struct RunatalPartialWriteOutput: Sendable {
    public let output: WriteOutput?
    public let errorMessage: String?
}

/// Handles typing-form normalization from `RuneKeyboardTables` (derived from
/// `wurda-alphabet` and `scripts/keyboard-typing-forms.toml`), divider handling,
/// segmented reading with foreign-rune explanations, and partial write recovery.
public enum RunatalReadService {
    public static let dividers: Set<Character> = ["᛫", "᛬", "᛭"]
    public static let maxInputCharacters = 200

    private static let elderKeys: [RuneKey] = RuneKeyboardTables.elder
    private static let youngerLBKeys: [RuneKey] = RuneKeyboardTables.youngerLongBranch
    private static let youngerSTKeys: [RuneKey] = RuneKeyboardTables.youngerShortTwig
    private static let medievalKeys: [RuneKey] = RuneKeyboardTables.medieval
    private static let angloKeys: [RuneKey] = RuneKeyboardTables.angloSaxon

    private static let elderCanonical: Set<Character> = canonicalSet(elderKeys)
    private static let youngerLBCanonical: Set<Character> = canonicalSet(youngerLBKeys)
    private static let youngerSTCanonical: Set<Character> = canonicalSet(youngerSTKeys)
    private static let medievalCanonical: Set<Character> = canonicalSet(medievalKeys)
    private static let angloCanonical: Set<Character> = canonicalSet(angloKeys)

    private static let elderTypingMap: [Character: Character] = typingMap(for: elderKeys, canonical: elderCanonical)
    private static let youngerLBTypingMap: [Character: Character] = typingMap(for: youngerLBKeys, canonical: youngerLBCanonical)
    private static let youngerSTTypingMap: [Character: Character] = typingMap(for: youngerSTKeys, canonical: youngerSTCanonical)
    private static let medievalTypingMap: [Character: Character] = typingMap(for: medievalKeys, canonical: medievalCanonical)
    private static let angloTypingMap: [Character: Character] = typingMap(for: angloKeys, canonical: angloCanonical)

    private static func canonicalSet(_ keys: [RuneKey]) -> Set<Character> {
        var set = Set<Character>()
        for k in keys {
            if let ch = k.rune.first, k.rune.count == 1 {
                set.insert(ch)
            }
        }
        return set
    }

    private static func typingMap(for keys: [RuneKey], canonical: Set<Character>) -> [Character: Character] {
        var map: [Character: Character] = [:]
        for key in keys {
            guard let target = key.rune.first, key.rune.count == 1 else { continue }
            for alt in key.alternates {
                guard let altCh = alt.first, alt.count == 1 else { continue }
                // Only map a typing form when the target alphabet does not already own it.
                if !canonical.contains(altCh) {
                    map[altCh] = target
                }
            }
        }
        return map
    }

    public static func isSeparator(_ ch: Character) -> Bool {
        ch.isWhitespace || ch.isNewline || dividers.contains(ch)
    }

    public static func alphabetDisplayName(language: WriteLanguage, oldNorseScript: OldNorseWriteScript) -> String {
        switch language {
        case .protoGermanic: return "Elder Futhark"
        case .oldNorse:
            switch oldNorseScript {
            case .longBranch, .shortTwig, .staveless: return "Younger Futhark"
            case .medieval: return "Medieval runes"
            }
        case .oldEnglish: return "Anglo-Saxon runes"
        }
    }

    /// Maps `ch` to the canonical sign expected by the engine for the selected
    /// alphabet/form, or returns `nil` if `ch` is not accepted in this alphabet.
    public static func normalizedRune(
        _ ch: Character,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript
    ) -> Character? {
        switch language {
        case .protoGermanic:
            if elderCanonical.contains(ch) { return ch }
            return elderTypingMap[ch]

        case .oldNorse:
            switch oldNorseScript {
            case .longBranch:
                if youngerLBCanonical.contains(ch) { return ch }
                return youngerLBTypingMap[ch]
            case .shortTwig:
                if youngerSTCanonical.contains(ch) { return ch }
                return youngerSTTypingMap[ch]
            case .staveless:
                // Engine pairing `non.younger-futhark.staveless` expects U+16D8 (m) and U+16E6 (R),
                // so map short-twig / alternate Younger forms to the staveless code points.
                let stavelessNormalized: Character = {
                    if ch == "\u{16D9}" { return "\u{16D8}" }
                    if ch == "\u{16E7}" { return "\u{16E6}" }
                    return ch
                }()
                if stavelessNormalized == "\u{16D8}" || stavelessNormalized == "\u{16E6}" {
                    return stavelessNormalized
                }
                if youngerSTCanonical.contains(ch) { return ch }
                if let mapped = youngerSTTypingMap[ch] {
                    if mapped == "\u{16D9}" { return "\u{16D8}" }
                    if mapped == "\u{16E7}" { return "\u{16E6}" }
                    return mapped
                }
                if youngerLBCanonical.contains(ch) { return ch }
                if let mapped = youngerLBTypingMap[ch] {
                    if mapped == "\u{16D9}" { return "\u{16D8}" }
                    if mapped == "\u{16E7}" { return "\u{16E6}" }
                    return mapped
                }
                return nil
            case .medieval:
                if medievalCanonical.contains(ch) { return ch }
                return medievalTypingMap[ch]
            }

        case .oldEnglish:
            if angloCanonical.contains(ch) { return ch }
            return angloTypingMap[ch]
        }
    }

    /// Returns the names of alphabets (using user-facing labels) that accept `ch`.
    public static func alphabetsContaining(_ ch: Character) -> [String] {
        var names: [String] = []
        if elderCanonical.contains(ch) {
            names.append("Elder Futhark")
        }
        if youngerLBCanonical.contains(ch) || youngerSTCanonical.contains(ch) {
            names.append("Younger Futhark")
        }
        if medievalCanonical.contains(ch) {
            names.append("Medieval runes")
        }
        if angloCanonical.contains(ch) {
            names.append("Anglo-Saxon runes")
        }
        return names
    }

    public static func read(
        input: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript,
        engineRead: (String, String) throws -> ReadResult
    ) throws -> RunatalReadOutput {
        // Bindrunes are read rune by rune, so the joiner is dropped once, for everything below.
        let plainInput = BindruneHelper.stripZWJ(input)
        let trimmed = plainInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return RunatalReadOutput(segments: [], warnings: [], foreignMessage: nil, suggestedSwitch: nil)
        }

        let pairing = language.primaryPairing(oldNorseScript: oldNorseScript)
        var segments: [ReadSegment] = []
        var warnings: [String] = []
        var seenWarnings = Set<String>()
        var unrecognizedChars: [Character] = []
        var seenUnrecognized = Set<Character>()

        var runBuffer = ""

        func flushRun() throws {
            guard !runBuffer.isEmpty else { return }
            let toRead = runBuffer
            runBuffer = ""
            // Split oversized runs safely so the engine never rejects long text unexpectedly.
            var offset = toRead.startIndex
            while offset < toRead.endIndex {
                let remaining = toRead.distance(from: offset, to: toRead.endIndex)
                let step = min(remaining, maxInputCharacters)
                let end = toRead.index(offset, offsetBy: step)
                let chunk = String(toRead[offset..<end])
                do {
                    let result = try engineRead(chunk, pairing)
                    appendTextSegment(result.transliteration, to: &segments)
                    for w in result.warnings {
                        // Runatal has no dictionary, so the engine's note that no words of
                        // the language are installed (its subject is the language) says nothing here.
                        if w.kind == "rule_note" && w.subject == language.rawValue { continue }
                        let msg = w.message.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !msg.isEmpty && seenWarnings.insert(msg).inserted {
                            warnings.append(msg)
                        }
                    }
                } catch let we as WurdaError where we.code == .unknownCharacter || we.code == .unmappedInput {
                    // Fall back character-by-character so a single unexpected sign
                    // never hides the readable text around it.
                    for inner in chunk {
                        if let single = try? engineRead(String(inner), pairing) {
                            appendTextSegment(single.transliteration, to: &segments)
                        } else {
                            segments.append(.unrecognized(inner))
                            if seenUnrecognized.insert(inner).inserted {
                                unrecognizedChars.append(inner)
                            }
                        }
                    }
                }
                offset = end
            }
        }

        for ch in plainInput {
            if isSeparator(ch) {
                try flushRun()
                if ch == "\n" || ch == "\r\n" || ch == "\r" {
                    appendTextSegment("\n", to: &segments)
                } else {
                    if let last = segments.last, case .text(let s) = last, !s.hasSuffix(" ") && !s.hasSuffix("\n") {
                        appendTextSegment(" ", to: &segments)
                    } else if segments.isEmpty {
                        continue
                    }
                }
                continue
            }

            if let norm = normalizedRune(ch, language: language, oldNorseScript: oldNorseScript) {
                runBuffer.append(norm)
            } else {
                // Before flagging as unrecognized, verify if engine accepts it natively.
                if let single = try? engineRead(String(ch), pairing), !single.transliteration.isEmpty {
                    runBuffer.append(ch)
                } else {
                    try flushRun()
                    segments.append(.unrecognized(ch))
                    if seenUnrecognized.insert(ch).inserted {
                        unrecognizedChars.append(ch)
                    }
                }
            }
        }
        try flushRun()

        // Trim leading/trailing plain whitespace segments.
        if let first = segments.first, case .text(let s) = first {
            let trimmedStart = String(s.drop(while: { $0 == " " }))
            if trimmedStart.isEmpty {
                segments.removeFirst()
            } else {
                segments[0] = .text(trimmedStart)
            }
        }
        if let last = segments.last, case .text(let s) = last {
            var copy = s
            while copy.hasSuffix(" ") { copy.removeLast() }
            if copy.isEmpty {
                segments.removeLast()
            } else {
                segments[segments.count - 1] = .text(copy)
            }
        }

        let foreignMessage = buildForeignMessage(
            unrecognized: unrecognizedChars,
            currentLanguage: language,
            currentScript: oldNorseScript
        )
        let suggestion = unrecognizedChars.isEmpty
            ? nil
            : findSwitchSuggestion(for: plainInput, excluding: (language, oldNorseScript))

        return RunatalReadOutput(
            segments: segments,
            warnings: warnings,
            foreignMessage: foreignMessage,
            suggestedSwitch: suggestion
        )
    }

    private static func appendTextSegment(_ text: String, to segments: inout [ReadSegment]) {
        guard !text.isEmpty else { return }
        if let last = segments.last, case .text(let existing) = last {
            segments[segments.count - 1] = .text(existing + text)
        } else {
            segments.append(.text(text))
        }
    }

    private static func buildForeignMessage(
        unrecognized: [Character],
        currentLanguage: WriteLanguage,
        currentScript: OldNorseWriteScript
    ) -> String? {
        guard !unrecognized.isEmpty else { return nil }
        let currentName = alphabetDisplayName(language: currentLanguage, oldNorseScript: currentScript)
        if unrecognized.count == 1 {
            let ch = unrecognized[0]
            let others = alphabetsContaining(ch).filter { $0 != currentName }
            if others.isEmpty {
                return "\(ch) is not in \(currentName)."
            } else if others.count == 1 {
                return "\(ch) is not in \(currentName). It is in \(others[0])."
            } else {
                let joined = others.dropLast().joined(separator: ", ") + " and " + others.last!
                return "\(ch) is not in \(currentName). It is in \(joined)."
            }
        }
        let list = unrecognized.map(String.init).joined(separator: ", ")
        return "\(list) are not in \(currentName)."
    }

    private static func findSwitchSuggestion(
        for input: String,
        excluding current: (WriteLanguage, OldNorseWriteScript)
    ) -> ReadSwitchSuggestion? {
        let nonSeparators = input.filter { !isSeparator($0) }
        guard !nonSeparators.isEmpty else { return nil }

        let candidates: [(language: WriteLanguage, script: OldNorseWriteScript, label: String)] = [
            (.protoGermanic, .longBranch, "Elder Futhark"),
            (.oldNorse, .longBranch, "Younger Futhark"),
            (.oldNorse, .shortTwig, "Younger Futhark"),
            (.oldNorse, .medieval, "Medieval runes"),
            (.oldEnglish, .longBranch, "Anglo-Saxon runes"),
        ]

        let currentName = alphabetDisplayName(language: current.0, oldNorseScript: current.1)
        for cand in candidates {
            if cand.language == current.0 && cand.script == current.1 {
                continue
            }
            if cand.label == currentName {
                continue
            }
            let allRecognized = nonSeparators.allSatisfy { ch in
                normalizedRune(ch, language: cand.language, oldNorseScript: cand.script) != nil
            }
            if allRecognized {
                return ReadSwitchSuggestion(
                    label: "Read as \(cand.label)",
                    language: cand.language,
                    oldNorseScript: cand.script
                )
            }
        }
        return nil
    }
}
