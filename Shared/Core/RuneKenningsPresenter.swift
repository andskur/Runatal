import Foundation
import Wurda

public enum KenningSourceLink: Hashable, Identifiable, Sendable {
    case poem(poemId: String, stanzaId: String, label: String)
    case inscription(id: String, label: String)
    case manuscript(urlString: String, label: String)

    public var id: String {
        switch self {
        case .poem(let poemId, let stanzaId, let label):
            return "poem:\(poemId):\(stanzaId):\(label)"
        case .inscription(let id, let label):
            return "ins:\(id):\(label)"
        case .manuscript(let urlString, let label):
            return "ms:\(urlString):\(label)"
        }
    }

    public var label: String {
        switch self {
        case .poem(_, _, let label),
             .inscription(_, let label),
             .manuscript(_, let label):
            return label
        }
    }
}

public struct PresentedKenningRow: Identifiable, Sendable {
    public let id: String
    public let phrase: String
    public let meaning: String?
    public let kind: String
    public let sourceKind: String
    public let manuscript: String?
    public let sources: [KenningSourceLink]
    public let variants: [PresentedKenningRow]

    public init(
        id: String,
        phrase: String,
        meaning: String?,
        kind: String,
        sourceKind: String,
        manuscript: String?,
        sources: [KenningSourceLink],
        variants: [PresentedKenningRow] = []
    ) {
        self.id = id
        self.phrase = phrase
        self.meaning = meaning
        self.kind = kind
        self.sourceKind = sourceKind
        self.manuscript = manuscript
        self.sources = sources
        self.variants = variants
    }
}

public struct WatchKenningRow: Identifiable, Sendable {
    public let id: String
    public let phrase: String
    public let meaning: String?
}

public struct RuneKenningsPresentation: Sendable {
    public static let laterManuscriptsSubtitle =
        "From Icelandic manuscripts of the 17th to 19th century, long after the Viking Age."
    public static let elderLaterFormsSubtitle = "About the later forms of this rune"

    public let isElderOnlyRelated: Bool
    public let kenningRows: [PresentedKenningRow]
    public let descriptionRows: [PresentedKenningRow]
    public let manuscriptRows: [PresentedKenningRow]

    public var isEmpty: Bool {
        kenningRows.isEmpty && descriptionRows.isEmpty && manuscriptRows.isEmpty
    }

    public var hasPoemOrInscriptionRows: Bool {
        !kenningRows.isEmpty || !descriptionRows.isEmpty
    }

    public var totalManuscriptCount: Int {
        manuscriptRows.count
    }

    public func visibleManuscriptRows(showAll: Bool, limit: Int = 3) -> [PresentedKenningRow] {
        showAll ? manuscriptRows : Array(manuscriptRows.prefix(limit))
    }

    /// At most 3 poem phrases (kennings first, then descriptions), never manuscripts.
    public func watchRows(limit: Int = 3) -> [WatchKenningRow] {
        let combined = (kenningRows + descriptionRows).filter { $0.sourceKind == "poem_stanza" }
        return Array(combined.prefix(limit)).map {
            WatchKenningRow(id: $0.id, phrase: $0.phrase, meaning: $0.meaning)
        }
    }
}

public enum RuneKenningsPresenter {
    private static let poemOrder: [String] = [
        "icelandic",
        "norwegian",
        "swedish",
        "old-english",
        "abecedarium-nordmannicum",
    ]

    public static func isNordicId(_ id: String) -> Bool {
        id.hasPrefix("yf-") || id.hasPrefix("med.")
    }

    public static func isNordicScript(_ scriptId: String) -> Bool {
        scriptId.hasPrefix("younger-futhark") || scriptId == "medieval-runes"
    }

    public static func isVariantId(_ id: String) -> Bool {
        id.contains(".var.")
    }

    public static func variantParentId(for id: String) -> String? {
        guard let range = id.range(of: ".var.") else { return nil }
        return String(id[..<range.lowerBound])
    }

    public static func poemId(from stanzaId: String) -> String {
        guard let dot = stanzaId.firstIndex(of: ".") else { return stanzaId }
        return String(stanzaId[..<dot])
    }

    public static func shortPoemLabel(for poemId: String) -> String {
        switch poemId {
        case "icelandic": return "Icelandic"
        case "norwegian": return "Norwegian"
        case "swedish": return "Swedish"
        case "old-english": return "Old English"
        case "abecedarium-nordmannicum": return "Abecedarium"
        default: return poemId
        }
    }

    private static func normKey(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func sourceLink(for k: LoreKenning, worksById: [String: LoreWork]) -> KenningSourceLink? {
        if k.sourceKind == "manuscript" {
            let label = (k.manuscript?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? k.sources.first.flatMap { s in
                    worksById[s.workId]?.title
                }
                ?? "Manuscript"
            let url = k.sources.compactMap { worksById[$0.workId]?.url }.first ?? ""
            return .manuscript(urlString: url, label: label)
        }
        if k.sourceKind == "inscription", let insId = k.inscriptionId {
            let label = k.inscriptionSignum ?? insId.uppercased()
            return .inscription(id: insId, label: label)
        }
        if let sid = k.stanzaId {
            let pid = poemId(from: sid)
            return .poem(poemId: pid, stanzaId: sid, label: shortPoemLabel(for: pid))
        }
        if let signum = k.inscriptionSignum, let insId = k.inscriptionId {
            return .inscription(id: insId, label: signum)
        }
        return nil
    }

    private static func poemRank(for k: LoreKenning) -> Int {
        if k.sourceKind == "inscription" { return 50 }
        guard let sid = k.stanzaId else { return 99 }
        let pid = poemId(from: sid)
        return poemOrder.firstIndex(of: pid) ?? 40
    }

    public static func present(
        for block: RuneBlock,
        in blocksById: [String: RuneBlock],
        kenningsByLetterId: [String: [LoreKenning]],
        worksById: [String: LoreWork]
    ) -> RuneKenningsPresentation {
        let isElder = block.scriptId == "elder-futhark"
        let isAnglo = block.scriptId == "anglo-frisian-futhorc"
        let isNordic = isNordicScript(block.scriptId)

        let targetIds: [String]
        if isElder {
            targetIds = Array(RuneRelationsResolver.sameRuneIds(for: block.letterId, in: blocksById)).sorted()
        } else if isNordic {
            targetIds = Array(
                RuneRelationsResolver.sameRuneIds(for: block.letterId, in: blocksById)
                    .filter { isNordicId($0) }
            ).sorted()
        } else {
            targetIds = [block.letterId]
        }

        var collectedById: [String: LoreKenning] = [:]
        var ownCount = 0
        for lid in targetIds {
            for k in kenningsByLetterId[lid] ?? [] {
                if isAnglo && (k.sourceKind == "manuscript" || k.letterId.map(isNordicId) == true) {
                    continue
                }
                if isNordic && k.sourceKind == "poem_stanza", let sid = k.stanzaId, sid.hasPrefix("old-english.") {
                    continue
                }
                if collectedById[k.id] == nil {
                    collectedById[k.id] = k
                    if lid == block.letterId {
                        ownCount += 1
                    }
                }
            }
        }

        let allItems = collectedById.values.sorted { a, b in
            let ra = poemRank(for: a)
            let rb = poemRank(for: b)
            if ra != rb { return ra < rb }
            return a.id.localizedStandardCompare(b.id) == .orderedAscending
        }

        let isElderOnlyRelated = isElder && ownCount == 0 && !allItems.isEmpty

        let primaryItems = allItems.filter { $0.sourceKind != "manuscript" }
        let manuscriptItems = isAnglo ? [] : allItems.filter { $0.sourceKind == "manuscript" }

        let (kenningRows, descriptionRows) = buildPrimaryRows(primaryItems, worksById: worksById)
        let manuscriptRows = buildManuscriptRows(manuscriptItems, worksById: worksById)

        return RuneKenningsPresentation(
            isElderOnlyRelated: isElderOnlyRelated,
            kenningRows: kenningRows,
            descriptionRows: descriptionRows,
            manuscriptRows: manuscriptRows
        )
    }

    private static func buildPrimaryRows(
        _ items: [LoreKenning],
        worksById: [String: LoreWork]
    ) -> (kennings: [PresentedKenningRow], descriptions: [PresentedKenningRow]) {
        var variantsByParent: [String: [LoreKenning]] = [:]
        var mains: [LoreKenning] = []

        for k in items {
            if isVariantId(k.id), let parent = variantParentId(for: k.id) {
                variantsByParent[parent, default: []].append(k)
            } else {
                mains.append(k)
            }
        }

        let mainIds = Set(mains.map(\.id))
        // Any variant whose parent is not present becomes a standalone row.
        for (parent, vars) in variantsByParent where !mainIds.contains(parent) {
            mains.append(contentsOf: vars)
        }

        func groupRows(_ subset: [LoreKenning]) -> [PresentedKenningRow] {
            var order: [String] = []
            var byPhrase: [String: (first: LoreKenning, sources: [KenningSourceLink], sourceIds: Set<String>, variants: [LoreKenning])] = [:]
            for k in subset {
                let key = normKey(k.normalised)
                let src = sourceLink(for: k, worksById: worksById)
                let vars = variantsByParent[k.id] ?? []
                if var entry = byPhrase[key] {
                    if let src, entry.sourceIds.insert(src.id).inserted {
                        entry.sources.append(src)
                    }
                    entry.variants.append(contentsOf: vars)
                    byPhrase[key] = entry
                } else {
                    var sids = Set<String>()
                    var slist: [KenningSourceLink] = []
                    if let src, sids.insert(src.id).inserted {
                        slist.append(src)
                    }
                    byPhrase[key] = (k, slist, sids, vars)
                    order.append(key)
                }
            }
            return order.compactMap { key in
                guard let entry = byPhrase[key] else { return nil }
                var seenVar = Set<String>()
                let varRows = entry.variants
                    .filter { seenVar.insert($0.id).inserted }
                    .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
                    .map { v in
                        PresentedKenningRow(
                            id: v.id,
                            phrase: v.normalised,
                            meaning: v.translations["en"]?.literal,
                            kind: v.kind,
                            sourceKind: v.sourceKind,
                            manuscript: v.manuscript,
                            sources: sourceLink(for: v, worksById: worksById).map { [$0] } ?? []
                        )
                    }
                return PresentedKenningRow(
                    id: entry.first.id,
                    phrase: entry.first.normalised,
                    meaning: entry.first.translations["en"]?.literal,
                    kind: entry.first.kind,
                    sourceKind: entry.first.sourceKind,
                    manuscript: entry.first.manuscript,
                    sources: entry.sources,
                    variants: varRows
                )
            }
        }

        let kList = mains.filter { $0.kind == "kenning" }
        let dList = mains.filter { $0.kind != "kenning" }
        return (groupRows(kList), groupRows(dList))
    }

    private static func buildManuscriptRows(
        _ items: [LoreKenning],
        worksById: [String: LoreWork]
    ) -> [PresentedKenningRow] {
        let sorted = items.sorted { a, b in
            if a.kind != b.kind {
                return a.kind == "kenning"
            }
            return a.id.localizedStandardCompare(b.id) == .orderedAscending
        }
        var order: [String] = []
        var byPhrase: [String: (first: LoreKenning, sources: [KenningSourceLink], sourceIds: Set<String>)] = [:]
        for k in sorted {
            let key = normKey(k.normalised)
            let src = sourceLink(for: k, worksById: worksById)
            if var entry = byPhrase[key] {
                if let src, entry.sourceIds.insert(src.id).inserted {
                    entry.sources.append(src)
                }
                byPhrase[key] = entry
            } else {
                var sids = Set<String>()
                var slist: [KenningSourceLink] = []
                if let src, sids.insert(src.id).inserted {
                    slist.append(src)
                }
                byPhrase[key] = (k, slist, sids)
                order.append(key)
            }
        }
        return order.compactMap { key in
            guard let entry = byPhrase[key] else { return nil }
            return PresentedKenningRow(
                id: entry.first.id,
                phrase: entry.first.normalised,
                meaning: entry.first.translations["en"]?.literal,
                kind: entry.first.kind,
                sourceKind: entry.first.sourceKind,
                manuscript: entry.first.manuscript,
                sources: entry.sources
            )
        }
    }
}
