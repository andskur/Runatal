import Foundation
import Wurda

/// Resolves "Other alphabets" for any rune block, including short-twig, staveless,
/// and medieval runes. The engine links those forms through the long-branch Younger
/// Futhark row, so this resolver walks through `yf-lb.*` (and `elder.*`) to reach
/// Elder Futhark and Anglo-Saxon futhorc partners without mixing meanings.
public struct RuneStanzaEntry: Identifiable, Sendable {
    public let match: LoreStanzaMatch
    public let sourceLetterId: String
    public let sourceRuneChar: String
    public let sourceRuneName: String
    public let sourceScriptId: String
    public let isOwn: Bool

    public var id: String { match.stanza.id }
}

public struct ResolvedRuneLink: Identifiable, Hashable, Sendable {
    public let letterId: String
    public let scriptId: String
    public let runeChar: String?
    public let name: String?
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

    public static let preferredPoemOrder: [String] = [
        "old-english",
        "norwegian",
        "icelandic",
        "swedish",
        "abecedarium-nordmannicum",
    ]

    /// Returns all letter IDs reachable from `letterId` by following ONLY `kind == .same`
    /// edges in BOTH directions (outgoing and incoming). Never follows `.sign`, `.name`, or `.derived`.
    public static func sameRuneIds(
        for letterId: String,
        in blocks: [String: RuneBlock]
    ) -> Set<String> {
        var adjacency: [String: Set<String>] = [:]
        for (id, blk) in blocks {
            for rel in blk.relatedRunes where rel.kind == .same {
                adjacency[id, default: []].insert(rel.letterId)
                adjacency[rel.letterId, default: []].insert(id)
            }
        }

        var visited: Set<String> = [letterId]
        var queue: [String] = [letterId]
        var idx = 0
        while idx < queue.count {
            let current = queue[idx]
            idx += 1
            for neighbor in adjacency[current] ?? [] {
                if visited.insert(neighbor).inserted {
                    queue.append(neighbor)
                }
            }
        }
        return visited
    }

    private static func primaryName(for block: RuneBlock) -> String {
        let entry = block.names.first(where: { !($0.description ?? false) }) ?? block.names.first
        return entry?.name ?? block.translit
    }

    private static func poemRank(_ poemId: String) -> Int {
        preferredPoemOrder.firstIndex(of: poemId) ?? 99
    }

    private static let canonicalStanzaScriptOrder: [String] = [
        "anglo-frisian-futhorc",
        "younger-futhark.long-branch",
        "medieval-runes",
        "younger-futhark.short-twig",
        "younger-futhark.staveless",
        "elder-futhark",
    ]

    private static func scriptRank(_ scriptId: String) -> Int {
        canonicalStanzaScriptOrder.firstIndex(of: scriptId) ?? 99
    }

    /// Collects own stanzas first, then stanzas from `same`-linked runes (in both
    /// directions), ordered: Old English, Norwegian, Icelandic, Swedish, Abecedarium Nordmannicum.
    public static func resolvedStanzas(
        for block: RuneBlock,
        in blocks: [String: RuneBlock]
    ) -> (own: [RuneStanzaEntry], related: [RuneStanzaEntry]) {
        let ownSorted = block.stanzas.sorted { a, b in
            let ra = poemRank(a.poemId)
            let rb = poemRank(b.poemId)
            if ra != rb { return ra < rb }
            return a.stanza.id.localizedStandardCompare(b.stanza.id) == .orderedAscending
        }
        let ownEntries = ownSorted.map { match in
            RuneStanzaEntry(
                match: match,
                sourceLetterId: block.letterId,
                sourceRuneChar: block.char ?? "",
                sourceRuneName: primaryName(for: block),
                sourceScriptId: block.scriptId,
                isOwn: true
            )
        }
        let ownIds = Set(ownEntries.map(\.id))

        let familyIds = sameRuneIds(for: block.letterId, in: blocks).subtracting([block.letterId])
        var bestByStanzaId: [String: (entry: RuneStanzaEntry, rank: Int)] = [:]

        for otherId in familyIds {
            guard let otherBlock = blocks[otherId] else { continue }
            for match in otherBlock.stanzas {
                let sid = match.stanza.id
                guard !ownIds.contains(sid) else { continue }
                let rank = scriptRank(otherBlock.scriptId)
                let entry = RuneStanzaEntry(
                    match: match,
                    sourceLetterId: otherBlock.letterId,
                    sourceRuneChar: otherBlock.char ?? "",
                    sourceRuneName: primaryName(for: otherBlock),
                    sourceScriptId: otherBlock.scriptId,
                    isOwn: false
                )
                if let existing = bestByStanzaId[sid] {
                    if rank < existing.rank || (rank == existing.rank && otherId < existing.entry.sourceLetterId) {
                        bestByStanzaId[sid] = (entry, rank)
                    }
                } else {
                    bestByStanzaId[sid] = (entry, rank)
                }
            }
        }

        let relatedEntries = bestByStanzaId.values.map(\.entry).sorted { a, b in
            let ra = poemRank(a.match.poemId)
            let rb = poemRank(b.match.poemId)
            if ra != rb { return ra < rb }
            return a.match.stanza.id.localizedStandardCompare(b.match.stanza.id) == .orderedAscending
        }

        return (ownEntries, relatedEntries)
    }

    /// Returns own kennings (`kind == "kenning"`) and, for Elder Futhark pages,
    /// related kennings from `same`-linked runes (deduplicated by `id`).
    public static func resolvedKennings(
        for block: RuneBlock,
        in blocks: [String: RuneBlock]
    ) -> (own: [LoreKenning], related: [LoreKenning]) {
        let own = block.kennings.filter { $0.kind == "kenning" }
        guard block.scriptId == "elder-futhark" else {
            return (own, [])
        }

        let ownIds = Set(own.map(\.id))
        var seen = ownIds
        var related: [LoreKenning] = []
        let familyIds = sameRuneIds(for: block.letterId, in: blocks)
            .subtracting([block.letterId])
            .sorted { a, b in
                let ba = blocks[a]?.scriptId ?? ""
                let bb = blocks[b]?.scriptId ?? ""
                let ra = scriptRank(ba)
                let rb = scriptRank(bb)
                if ra != rb { return ra < rb }
                return a < b
            }
        for otherId in familyIds {
            guard let otherBlock = blocks[otherId] else { continue }
            for k in otherBlock.kennings where k.kind == "kenning" {
                if seen.insert(k.id).inserted {
                    related.append(k)
                }
            }
        }
        return (own, related)
    }
}
