import Foundation
import Wurda

/// Resolves "Other alphabets" for any rune block, including short-twig, staveless,
/// and medieval runes. The engine links those forms through the long-branch Younger
/// Futhark row, so this resolver walks through `yf-lb.*` (and `elder.*`) to reach
/// Elder Futhark and Anglo-Saxon futhorc partners without mixing meanings.
public struct ResolvedRuneLink: Identifiable, Hashable, Sendable {
    public let letterId: String
    public let scriptId: String
    public let runeChar: String?
    public let name: String?
    public let status: String?
    public let isUncertainName: Bool
    public let isDescriptionName: Bool
    public let kind: String
    public let sources: [String]
    public let note: String?
    public let viaLongBranch: Bool

    public var id: String { letterId }

    public var scriptDisplayName: String {
        switch scriptId {
        case "elder-futhark": return "Elder Futhark"
        case "younger-futhark.long-branch": return "Younger Futhark"
        case "younger-futhark.short-twig": return "Younger Futhark (short-twig)"
        case "younger-futhark.staveless": return "Younger Futhark (staveless)"
        case "medieval-runes": return "Medieval runes"
        case "anglo-frisian-futhorc": return "Anglo-Saxon runes"
        default: return scriptId
        }
    }
}

public enum RuneRelationsResolver {
    public static let preferredScripts: [String] = [
        "elder-futhark",
        "younger-futhark.long-branch",
        "younger-futhark.short-twig",
        "younger-futhark.staveless",
        "medieval-runes",
        "anglo-frisian-futhorc",
    ]

    public static func isIndirectNordic(_ scriptId: String) -> Bool {
        scriptId == "younger-futhark.short-twig"
            || scriptId == "younger-futhark.staveless"
            || scriptId == "medieval-runes"
    }

    /// Returns all reachable cross-alphabet links for `block`, following `same` links
    /// through the long-branch Younger Futhark rune when starting from short-twig,
    /// staveless, or medieval runes so Elder Futhark and Anglo-Saxon partners appear.
    public static func resolve(
        for block: RuneBlock,
        using lookup: (String) -> RuneBlock?
    ) -> [ResolvedRuneLink] {
        var result: [ResolvedRuneLink] = []
        var seen: Set<String> = [block.letterId]

        func append(_ rel: RuneLinkSummary, viaLongBranch: Bool) {
            guard !seen.contains(rel.letterId) else { return }
            seen.insert(rel.letterId)
            let target = lookup(rel.letterId)
            let primaryName = target?.names.first(where: { !($0.description ?? false) }) ?? target?.names.first
            result.append(
                ResolvedRuneLink(
                    letterId: rel.letterId,
                    scriptId: rel.scriptId,
                    runeChar: rel.char,
                    name: rel.name ?? primaryName?.name,
                    status: target?.meaning?.status,
                    isUncertainName: primaryName?.uncertain ?? false,
                    isDescriptionName: primaryName?.description ?? false,
                    kind: rel.kind.rawValue,
                    sources: rel.sources,
                    note: rel.note,
                    viaLongBranch: viaLongBranch
                )
            )
        }

        // 1. Direct links emitted by the engine on this rune.
        for rel in block.relatedRunes {
            append(rel, viaLongBranch: false)
        }

        // 2. If starting from short-twig, staveless, or medieval, hop through `yf-lb.*`
        //    (and then `elder.*`) to discover Elder Futhark and Anglo-Saxon partners.
        if isIndirectNordic(block.scriptId) {
            let lbIds = block.relatedRunes
                .filter { $0.scriptId == "younger-futhark.long-branch" && $0.kind == .same }
                .map(\.letterId)
            for lbId in lbIds {
                guard let lbBlock = lookup(lbId) else { continue }
                for rel in lbBlock.relatedRunes {
                    append(rel, viaLongBranch: true)
                    if rel.scriptId == "elder-futhark", let elderBlock = lookup(rel.letterId) {
                        for eRel in elderBlock.relatedRunes where eRel.scriptId == "anglo-frisian-futhorc" {
                            append(eRel, viaLongBranch: true)
                        }
                    }
                }
            }
        } else if block.scriptId == "younger-futhark.long-branch" {
            for rel in block.relatedRunes where rel.scriptId == "elder-futhark" {
                guard let elderBlock = lookup(rel.letterId) else { continue }
                for eRel in elderBlock.relatedRunes where eRel.scriptId == "anglo-frisian-futhorc" {
                    append(eRel, viaLongBranch: false)
                }
            }
        }

        return result.sorted { lhs, rhs in
            let li = preferredScripts.firstIndex(of: lhs.scriptId) ?? 99
            let ri = preferredScripts.firstIndex(of: rhs.scriptId) ?? 99
            if li != ri { return li < ri }
            return lhs.letterId < rhs.letterId
        }
    }

    /// Returns cross-alphabet partners from other script families for the clean
    /// "Other alphabets" card on the rune page.
    public static func crossAlphabetLinks(
        for block: RuneBlock,
        using lookup: (String) -> RuneBlock?
    ) -> [ResolvedRuneLink] {
        let all = resolve(for: block, using: lookup)
        let isNordic = block.scriptId.hasPrefix("younger-futhark") || block.scriptId == "medieval-runes"
        return all.filter { link in
            if link.scriptId == block.scriptId { return false }
            if isNordic && (link.scriptId.hasPrefix("younger-futhark") || link.scriptId == "medieval-runes") {
                return false
            }
            return true
        }
    }
}
