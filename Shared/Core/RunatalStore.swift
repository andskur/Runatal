import Foundation
import Observation
import Wurda

public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case runes
    case poems
    case write
    case finds
    case more

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .runes: return "Runes"
        case .poems: return "Poems"
        case .write: return "Write"
        case .finds: return "Finds"
        case .more: return "More"
        }
    }

    public var systemImage: String {
        switch self {
        case .runes: return "character"
        case .poems: return "text.alignleft"
        case .write: return "pencil"
        case .finds: return "building.columns"
        case .more: return "ellipsis.circle"
        }
    }
}

public struct WriteOutput: Sendable {
    public let primary: WriteResult
    public let primaryScriptId: String
    public let variants: [(label: String, scriptId: String, result: WriteResult)]
}

public struct NA104KenningEntry: Identifiable, Sendable {
    public let kenning: LoreKenning
    public let targetLetterId: String
    public let runeChar: String
    public let runeName: String
    public let meaningHint: String?

    public var id: String { kenning.id }
}

@MainActor
@Observable
public final class RunatalStore {
    public enum LoadState: Sendable {
        case loading
        case ready
        case failed(String)
    }

    public var loadState: LoadState = .loading
    public var selectedTab: AppTab = .runes
    public var selectedScriptTab: RuneScriptTab = .elder
    public var youngerForm: YoungerForm = .longBranch

    public var scriptsById: [String: ScriptSummary] = [:]
    public var runeBlocksById: [String: RuneBlock] = [:]
    public var runeSourcesById: [String: [LoreWork]] = [:]
    public var poemSummaries: [LorePoemSummary] = []
    public var loadedPoems: [String: LorePoem] = [:]
    public var poemSources: [LoreWork] = []
    public var packLicence: String = ""
    public var finds: [LoadedFind] = []
    public var na104Kennings: [NA104KenningEntry] = []
    public var icelandicParallels: [(kenning: LoreKenning, runeName: String)] = []
    public var coreInfo: InfoResult?

    public var selectedRuneId: String?
    public var selectedPoemId: String?
    public var runesPath: [String] = []
    public var poemsPath: [String] = []
    public var findsPath: [String] = []
    #if DEBUG
    public var debugWriteLanguage: WriteLanguage?
    public var debugWriteText: String?
    public var debugWriteScript: OldNorseWriteScript?
    #endif

    public private(set) var engine: RunatalEngine?

    public init() {}

    public func loadIfNeeded(bundle: Bundle = .main) async {
        guard case .loading = loadState else { return }
        LegacyDatabaseCleaner.cleanIfNeeded()
        do {
            let loaded = try await RunatalEngine.loadBundled(bundle: bundle)
            let snapshot = try await Task.detached(priority: .userInitiated) {
                try Self.buildSnapshot(from: loaded.wurda)
            }.value
            self.engine = loaded
            self.scriptsById = snapshot.scriptsById
            self.runeBlocksById = snapshot.runeBlocksById
            self.runeSourcesById = snapshot.runeSourcesById
            self.poemSummaries = snapshot.poemSummaries
            self.loadedPoems = snapshot.loadedPoems
            self.poemSources = snapshot.poemSources
            self.packLicence = snapshot.packLicence
            self.finds = snapshot.finds
            self.na104Kennings = snapshot.na104Kennings
            self.icelandicParallels = snapshot.icelandicParallels
            self.coreInfo = snapshot.coreInfo
            if self.selectedRuneId == nil {
                self.selectedRuneId = self.letters(for: self.currentScriptId).first?.id
            }
            if self.selectedPoemId == nil {
                self.selectedPoemId = self.poemSummaries.first(where: { $0.id == "icelandic" })?.id
                    ?? self.poemSummaries.first?.id
            }
            self.loadState = .ready
            #if DEBUG
            Task { @MainActor [weak self] in
                self?.applyDebugLaunchArgs()
            }
            #endif
        } catch {
            self.loadState = .failed(error.localizedDescription)
        }
    }

    public func configure(with engine: RunatalEngine) throws {
        let snapshot = try Self.buildSnapshot(from: engine.wurda)
        self.engine = engine
        self.scriptsById = snapshot.scriptsById
        self.runeBlocksById = snapshot.runeBlocksById
        self.runeSourcesById = snapshot.runeSourcesById
        self.poemSummaries = snapshot.poemSummaries
        self.loadedPoems = snapshot.loadedPoems
        self.poemSources = snapshot.poemSources
        self.packLicence = snapshot.packLicence
        self.finds = snapshot.finds
        self.na104Kennings = snapshot.na104Kennings
        self.icelandicParallels = snapshot.icelandicParallels
        self.coreInfo = snapshot.coreInfo
        self.loadState = .ready
    }

    public var currentScriptId: String {
        switch selectedScriptTab {
        case .elder: return "elder-futhark"
        case .younger: return youngerForm.scriptId
        case .medieval: return "medieval-runes"
        case .angloSaxon: return "anglo-frisian-futhorc"
        }
    }

    public func letters(for scriptId: String) -> [ScriptLetter] {
        scriptsById[scriptId]?.letters ?? []
    }

    public func runeBlock(for letterId: String) -> RuneBlock? {
        runeBlocksById[letterId]
    }

    public func otherAlphabetLinks(for block: RuneBlock) -> [ResolvedRuneLink] {
        RuneRelationsResolver.crossAlphabetLinks(for: block) { [weak self] id in
            self?.runeBlocksById[id]
        }
    }

    public func allResolvedLinks(for block: RuneBlock) -> [ResolvedRuneLink] {
        RuneRelationsResolver.resolve(for: block) { [weak self] id in
            self?.runeBlocksById[id]
        }
    }

    public func finds(in section: FindSection) -> [LoadedFind] {
        finds.filter { $0.spec.section == section }
    }

    public func inscriptionsMentioning(letterId: String) -> [LoadedFind] {
        guard let block = runeBlocksById[letterId] else { return [] }
        let ids = Set(block.inscriptions.map(\.inscriptionId))
        return finds.filter { ids.contains($0.id) }
    }

    public func write(
        text: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript = .longBranch
    ) throws -> WriteOutput {
        guard let wurda = engine?.wurda else {
            throw RunatalLoadError.missingRuneLorePack
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let primaryPairing = language.primaryPairing(oldNorseScript: oldNorseScript)
        let primaryScriptId = language.primaryScriptId(oldNorseScript: oldNorseScript)
        let primary = try wurda.write(WriteRequest(textOrId: trimmed, pairing: primaryPairing, trace: true))
        var variants: [(label: String, scriptId: String, result: WriteResult)] = []
        for v in language.variantPairings(oldNorseScript: oldNorseScript) {
            if let vr = try? wurda.write(WriteRequest(textOrId: trimmed, pairing: v.pairingId, trace: false)) {
                variants.append((v.label, v.scriptId, vr))
            }
        }
        return WriteOutput(primary: primary, primaryScriptId: primaryScriptId, variants: variants)
    }

    public func read(
        runes: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript = .longBranch
    ) throws -> ReadResult {
        guard let wurda = engine?.wurda else {
            throw RunatalLoadError.missingRuneLorePack
        }
        let trimmed = runes.trimmingCharacters(in: .whitespacesAndNewlines)
        return try wurda.read(ReadRequest(runes: trimmed, pairing: language.primaryPairing(oldNorseScript: oldNorseScript)))
    }

    public func openRune(letterId: String) {
        if let block = runeBlocksById[letterId] {
            switch block.scriptId {
            case "elder-futhark":
                selectedScriptTab = .elder
            case "younger-futhark.long-branch":
                selectedScriptTab = .younger
                youngerForm = .longBranch
            case "younger-futhark.short-twig":
                selectedScriptTab = .younger
                youngerForm = .shortTwig
            case "younger-futhark.staveless":
                selectedScriptTab = .younger
                youngerForm = .staveless
            case "medieval-runes":
                selectedScriptTab = .medieval
            case "anglo-frisian-futhorc":
                selectedScriptTab = .angloSaxon
            default:
                break
            }
        }
        selectedRuneId = letterId
        selectedTab = .runes
        if runesPath.last != letterId {
            runesPath.append(letterId)
        }
    }

    public func openPoem(id: String) {
        selectedPoemId = id
        selectedTab = .poems
        if poemsPath.last != id {
            poemsPath.append(id)
        }
    }

    nonisolated public static func primaryNameEntry(for letter: ScriptLetter) -> ScriptLetterName? {
        let names = letter.names ?? []
        return names.first(where: { !($0.description ?? false) }) ?? names.first
    }

    nonisolated public static func primaryName(for letter: ScriptLetter) -> String {
        primaryNameEntry(for: letter)?.name ?? letter.translit
    }

    nonisolated public static func isUncertainName(for letter: ScriptLetter) -> Bool {
        primaryNameEntry(for: letter)?.uncertain ?? false
    }

    nonisolated public static func primaryNameEntry(for block: RuneBlock) -> ScriptLetterName? {
        block.names.first(where: { !($0.description ?? false) }) ?? block.names.first
    }

    nonisolated public static func primaryName(for block: RuneBlock) -> String {
        primaryNameEntry(for: block)?.name ?? block.translit
    }

    nonisolated public static func spokenName(for letter: ScriptLetter) -> String {
        let name = primaryName(for: letter).replacingOccurrences(of: "*", with: "")
        let uncertain = isUncertainName(for: letter) ? ", uncertain name" : ""
        return "\(name), sound \(letter.translit)\(uncertain)"
    }

    nonisolated public static func sourceTitle(for workId: String, in works: [LoreWork]) -> String? {
        guard let w = works.first(where: { $0.id == workId }) else { return nil }
        return "\(w.author) (\(w.year)), \(w.title)"
    }

    // MARK: - Snapshot Loading (off main thread)

    private struct Snapshot: Sendable {
        let scriptsById: [String: ScriptSummary]
        let runeBlocksById: [String: RuneBlock]
        let runeSourcesById: [String: [LoreWork]]
        let poemSummaries: [LorePoemSummary]
        let loadedPoems: [String: LorePoem]
        let poemSources: [LoreWork]
        let packLicence: String
        let finds: [LoadedFind]
        let na104Kennings: [NA104KenningEntry]
        let icelandicParallels: [(kenning: LoreKenning, runeName: String)]
        let coreInfo: InfoResult
    }

    nonisolated private static func buildSnapshot(from wurda: Wurda) throws -> Snapshot {
        let info = try wurda.info()
        let allScripts = try wurda.scripts()
        var scriptsById: [String: ScriptSummary] = [:]
        for s in allScripts {
            scriptsById[s.id] = s
        }

        // Preload every rune block across all 6 runic scripts for instant navigation
        // and cross-alphabet link traversal (including short-twig, staveless, medieval).
        var blocks: [String: RuneBlock] = [:]
        var runeSources: [String: [LoreWork]] = [:]
        for sid in RuneRelationsResolver.preferredScripts {
            guard let script = scriptsById[sid] else { continue }
            for letter in script.letters {
                if let res = try? wurda.rune(letter.id, script: sid), let blk = res.blocks.first {
                    blocks[blk.letterId] = blk
                    if !res.sources.isEmpty {
                        runeSources[blk.letterId] = res.sources
                    }
                }
            }
        }

        let poemList = try wurda.poems()
        let preferredOrder = ["old-english", "norwegian", "icelandic", "swedish", "abecedarium-nordmannicum"]
        let sortedSummaries = poemList.poems.sorted { a, b in
            let ai = preferredOrder.firstIndex(of: a.id) ?? 99
            let bi = preferredOrder.firstIndex(of: b.id) ?? 99
            if ai != bi { return ai < bi }
            return a.name < b.name
        }

        var loadedPoems: [String: LorePoem] = [:]
        var allWorksById: [String: LoreWork] = [:]
        for w in poemList.sources { allWorksById[w.id] = w }
        for s in sortedSummaries {
            if let pr = try? wurda.poem(s.id), let full = pr.poem {
                loadedPoems[full.id] = full
                for w in pr.sources { allWorksById[w.id] = w }
            }
        }

        // Load curated Finds from the bundled signed inscription packs.
        var finds: [LoadedFind] = []
        for spec in CuratedFindSpec.all {
            if let ins = try? wurda.inscription(spec.id) {
                if spec.section == .angloSaxon && (ins.runes?.isEmpty ?? true) {
                    continue
                }
                finds.append(LoadedFind(spec: spec, inscription: ins))
            }
        }

        // Extract N A104 kennings in rune-row order (kaun, ur, thurs, reid, ur, naudr).
        var na104List: [NA104KenningEntry] = []
        for blk in blocks.values where blk.scriptId == "medieval-runes" {
            for k in blk.kennings where k.inscriptionId == "n-a104" {
                let target = blocks[k.letterId ?? blk.letterId] ?? blk
                na104List.append(
                    NA104KenningEntry(
                        kenning: k,
                        targetLetterId: target.letterId,
                        runeChar: target.char ?? "",
                        runeName: primaryName(for: target),
                        meaningHint: firstGloss(target.meaning?.meanings["en"]?.gloss)
                    )
                )
            }
        }
        // Deduplicate by kenning id and sort by `n-a104.N` order.
        var seenK = Set<String>()
        na104List = na104List
            .filter { seenK.insert($0.kenning.id).inserted }
            .sorted { $0.kenning.id.localizedStandardCompare($1.kenning.id) == .orderedAscending }

        // Icelandic poem parallels for N A104 (reið `jórs erfiði` and þurs `kletta búi`).
        var parallels: [(kenning: LoreKenning, runeName: String)] = []
        for lid in ["med.reid", "med.thurs"] {
            guard let blk = blocks[lid] else { continue }
            for k in blk.kennings where k.sourceKind == "poem_stanza" && k.stanzaId?.hasPrefix("icelandic.") == true {
                if k.normalised.contains("erfiði") || k.normalised.contains("kletta búi") {
                    parallels.append((k, primaryName(for: blk)))
                }
            }
        }

        return Snapshot(
            scriptsById: scriptsById,
            runeBlocksById: blocks,
            runeSourcesById: runeSources,
            poemSummaries: sortedSummaries,
            loadedPoems: loadedPoems,
            poemSources: allWorksById.values.sorted { $0.id < $1.id },
            packLicence: poemList.licence,
            finds: finds,
            na104Kennings: na104List,
            icelandicParallels: parallels,
            coreInfo: info
        )
    }

    public nonisolated static func formatVerse(_ text: String) -> String {
        text
            .replacingOccurrences(of: " / ", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public nonisolated static func firstVerseLine(_ text: String) -> String {
        text.components(separatedBy: " / ").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? text
    }

    public nonisolated static func firstGloss(_ gloss: String?) -> String? {
        guard let gloss else { return nil }
        let trimmed = gloss.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let firstPart = trimmed
            .components(separatedBy: ";").first?
            .components(separatedBy: ",").first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (firstPart?.isEmpty == false) ? firstPart : trimmed
    }

    public nonisolated static func scriptDisplayLabel(for scriptId: String) -> String {
        switch scriptId {
        case "elder-futhark": return "Elder Futhark"
        case "younger-futhark.long-branch": return "Long-branch"
        case "younger-futhark.short-twig": return "Short-twig"
        case "younger-futhark.staveless": return "Staveless"
        case "medieval-runes": return "Medieval runes"
        case "anglo-frisian-futhorc": return "Anglo-Saxon runes"
        default: return scriptId
        }
    }

    #if DEBUG
    private func applyDebugLaunchArgs() {
        let args = ProcessInfo.processInfo.arguments
        func value(after flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        if let tabRaw = value(after: "--tab"), let tab = AppTab(rawValue: tabRaw) {
            selectedTab = tab
        }
        if let script = value(after: "--script") {
            switch script {
            case "elder": selectedScriptTab = .elder
            case "younger": selectedScriptTab = .younger
            case "younger-st":
                selectedScriptTab = .younger
                youngerForm = .shortTwig
            case "younger-sl":
                selectedScriptTab = .younger
                youngerForm = .staveless
            case "medieval":
                selectedScriptTab = .medieval
            case "anglo": selectedScriptTab = .angloSaxon
            default: break
            }
        }
        if let runeId = value(after: "--rune") {
            openRune(letterId: runeId)
        }
        if let poemId = value(after: "--poem") {
            openPoem(id: poemId)
        }
        if let findId = value(after: "--find") {
            selectedTab = .finds
            findsPath = [findId]
        }
        if let langRaw = value(after: "--write-lang"), let lang = WriteLanguage(rawValue: langRaw) {
            selectedTab = .write
            debugWriteLanguage = lang
            debugWriteText = value(after: "--write-text") ?? lang.sampleWord
            if let ws = value(after: "--write-script"), let parsed = OldNorseWriteScript(rawValue: ws) {
                debugWriteScript = parsed
            }
        }
    }
    #endif
}
