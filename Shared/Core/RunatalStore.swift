import Foundation
import Observation
import Wurda
#if !os(watchOS)
import WurdaMapUI
#endif

public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case runes
    case poems
    case write
    case inscriptions
    case more

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .runes: return "Runes"
        case .poems: return "Poems"
        case .write: return "Write"
        case .inscriptions: return "Inscriptions"
        case .more: return "More"
        }
    }

    public var systemImage: String {
        switch self {
        case .runes: return "character"
        case .poems: return "text.alignleft"
        case .write: return "pencil"
        case .inscriptions: return "rectangle.portrait"
        case .more: return "ellipsis.circle"
        }
    }
}

public enum PoemDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case both = "Both"
    case original = "Original"
    case translation = "Translation"
    public var id: String { rawValue }
}

public enum AppRoute: Hashable, Sendable {
    case rune(letterId: String)
    case poem(id: String, stanzaId: String? = nil)
    case inscription(id: String)
    case runeInscriptions(letterId: String)
    case moreKeyboard
    case moreKennings
    case moreSources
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
    public var kenningsByLetterId: [String: [LoreKenning]] = [:]
    public var kenningWorksById: [String: LoreWork] = [:]
    public var poemSummaries: [LorePoemSummary] = []
    public var loadedPoems: [String: LorePoem] = [:]
    public var poemSources: [LoreWork] = []
    public var allSources: [LoreWork] = []
    public var runeNameSources: [String] = []
    public var packLicence: String = ""
    public var na104Kennings: [NA104KenningEntry] = []
    public var icelandicParallels: [(kenning: LoreKenning, runeName: String)] = []
    public var coreInfo: InfoResult?

    public var allInscriptions: [IndexedInscription] = []
    public var inscriptionsById: [String: IndexedInscription] = [:]
    public var runeInscriptionIndex: RuneInscriptionIndex = .empty
    public var inscriptionsLoading = false
    public var inscriptionsError: String?
    public var photoStore: InscriptionPhotoStore = .empty
    public var runeLinkedInscriptionsById: [String: RuneInscriptionLink] = [:]

    public var selectedRuneId: String?
    public var selectedPoemId: String?
    public var selectedInscriptionId: String?
    public var runesPath: [AppRoute] = []
    public var poemsPath: [AppRoute] = []
    public var writePath: [AppRoute] = []
    public var inscriptionsPath: [AppRoute] = []
    public var morePath: [AppRoute] = []

    // Persistent UI state preserved across tab switches, back navigation, and resizes.
    public var inscriptionsQuery: String = ""
    public var inscriptionsAge: InscriptionAgeFilter = .all
    public var inscriptionsRegion: InscriptionRegionFilter = .all
    public var inscriptionsPhotoOnly: Bool = false
    public var inscriptionsRuneFilterId: String?
    public var placeholderEnrichmentVersion: Int = 0
    public private(set) var runeIndexVersion: Int = 0
    public var poemDisplayModes: [String: PoemDisplayMode] = [:]

    #if !os(watchOS)
    public var mapState = RunatalInscriptionsMapState()
    public private(set) var mapGeometryAndPoints: RunatalMapDataStore.GeometryAndPoints?
    public private(set) var mapGeometryLoadFailed = false
    public private(set) var mapFacets: InscriptionsFacetsFile?
    public private(set) var mapFacetsLoadFailed = false
    private var mapFacetsLoadTask: Task<InscriptionsFacetsFile?, Never>?
    private var mapGeometryLoadTask: Task<RunatalMapDataStore.GeometryAndPoints?, Never>?
    #endif

    #if DEBUG
    public var debugWriteLanguage: WriteLanguage?
    public var debugWriteText: String?
    public var debugWriteScript: OldNorseWriteScript?
    public var debugInscriptionsQuery: String?
    public var debugInscriptionsPhotoOnly: Bool?
    public var debugInscriptionsAge: InscriptionAgeFilter?
    public var debugMoreSection: String?
    #endif

    public private(set) var engine: RunatalEngine?
    private var photoLoadTask: Task<Void, Never>?
    private var photosLoaded = false
    private var inscriptionsLoadTask: Task<Void, Never>?
    private var detailCache: [String: InscriptionResult] = [:]
    private var bindrunesCache: [String: [BindruneCombination]] = [:]

    public func bindrunes(for scriptId: String) -> [BindruneCombination] {
        if let cached = bindrunesCache[scriptId] {
            return cached
        }
        guard let result = try? engine?.wurda.bindrunes(scriptId) else {
            return []
        }
        bindrunesCache[scriptId] = result.combinations
        return result.combinations
    }

    public init() {}

    public func loadIfNeeded(bundle: Bundle = .main) async {
        guard case .loading = loadState else { return }
        let startTime = CFAbsoluteTimeGetCurrent()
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
            self.kenningsByLetterId = snapshot.kenningsByLetterId
            self.kenningWorksById = snapshot.kenningWorksById
            self.poemSummaries = snapshot.poemSummaries
            self.loadedPoems = snapshot.loadedPoems
            self.poemSources = snapshot.poemSources
            self.allSources = snapshot.allSources
            self.runeNameSources = snapshot.runeNameSources
            self.packLicence = snapshot.packLicence
            self.na104Kennings = snapshot.na104Kennings
            self.icelandicParallels = snapshot.icelandicParallels
            self.runeLinkedInscriptionsById = snapshot.runeLinkedInscriptionsById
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
            let readyMs = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
            fputs(String(format: "PERF: core ready in %.1f ms\n", readyMs), stderr)
            #else
            _ = startTime
            #endif

            #if !os(watchOS)
            // Start loading photo index and inscriptions off the main thread on iOS/iPadOS/macOS only.
            // watchOS has no inscriptions list or photos.
            self.startPhotosLoad(bundle: bundle)
            self.startInscriptionsLoad(bundle: bundle)
            #endif

            #if DEBUG
            Task { @MainActor [weak self] in
                self?.applyDebugLaunchArgs()
            }
            #endif
        } catch {
            self.loadState = .failed(RunatalErrorFormatter.loadMessage(for: error))
        }
    }

    public func retryLoad(bundle: Bundle = .main) async {
        loadState = .loading
        await loadIfNeeded(bundle: bundle)
    }

    public func retryInscriptionsLoad(bundle: Bundle = .main) {
        #if os(watchOS)
        return
        #else
        inscriptionsLoadTask = nil
        inscriptionsError = nil
        startInscriptionsLoad(bundle: bundle)
        #endif
    }

    public func ensurePhotosLoaded(bundle: Bundle = .main) async {
        #if os(watchOS)
        return
        #else
        if photosLoaded { return }
        if photoLoadTask == nil {
            startPhotosLoad(bundle: bundle)
        }
        await photoLoadTask?.value
        #endif
    }

    public func ensureInscriptionsLoaded(bundle: Bundle = .main) async {
        #if os(watchOS)
        return
        #else
        if !allInscriptions.isEmpty { return }
        if inscriptionsLoadTask == nil {
            startInscriptionsLoad(bundle: bundle)
        }
        await inscriptionsLoadTask?.value
        #endif
    }

    #if !os(watchOS)
    public func ensureMapFacetsLoaded(bundle: Bundle = .main) async -> InscriptionsFacetsFile? {
        if let mapFacets { return mapFacets }
        if let existing = mapFacetsLoadTask {
            return await existing.value
        }
        let task = Task<InscriptionsFacetsFile?, Never> {
            await Task.detached(priority: .userInitiated) {
                RunatalMapDataStore.loadFacets(from: bundle, subdirectory: "Map")
            }.value
        }
        mapFacetsLoadTask = task
        let loaded = await task.value
        mapFacetsLoadTask = nil
        if let loaded {
            self.mapFacets = loaded
            self.mapFacetsLoadFailed = false
            self.mapState.updateFacets(loaded)
        } else {
            self.mapFacetsLoadFailed = true
        }
        return loaded
    }

    public func ensureMapGeometryAndPointsLoaded(bundle: Bundle = .main) async -> RunatalMapDataStore.GeometryAndPoints? {
        if let mapGeometryAndPoints { return mapGeometryAndPoints }
        if let existing = mapGeometryLoadTask {
            return await existing.value
        }
        #if DEBUG
        let t0 = CFAbsoluteTimeGetCurrent()
        #endif
        let task = Task<RunatalMapDataStore.GeometryAndPoints?, Never> {
            await Task.detached(priority: .userInitiated) {
                RunatalMapDataStore.loadGeometryAndPoints(from: bundle, subdirectory: "Map")
            }.value
        }
        mapGeometryLoadTask = task
        let loaded = await task.value
        mapGeometryLoadTask = nil
        if let loaded {
            self.mapGeometryAndPoints = loaded
            self.mapGeometryLoadFailed = false
            self.mapState.updatePoints(loaded.points)
            #if DEBUG
            let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000
            fputs(String(format: "PERF: map geometry+points ready in %.1f ms\n", ms), stderr)
            #endif
        } else {
            self.mapGeometryLoadFailed = true
        }
        return loaded
    }

    public func openMapForInscription(id: String) {
        selectedTab = .inscriptions
        inscriptionsPath = []
        mapState.requestOpenMapForInscription(id)
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.ensureInscriptionsLoaded()
            _ = await self.ensureMapFacetsLoaded()
            _ = await self.ensureMapGeometryAndPointsLoaded()
        }
    }

    public func setMapDataForTesting(
        geometryAndPoints: RunatalMapDataStore.GeometryAndPoints?,
        facets: InscriptionsFacetsFile?
    ) {
        self.mapGeometryAndPoints = geometryAndPoints
        self.mapGeometryLoadFailed = (geometryAndPoints == nil)
        self.mapFacets = facets
        self.mapFacetsLoadFailed = (facets == nil)
        self.mapState.configure(
            inscriptions: self.allInscriptions,
            facets: facets,
            photoIDs: Set(self.photoStore.firstLocalPhotoURLByID.keys),
            points: geometryAndPoints?.points,
            forceReindex: true
        )
    }
    #endif

    #if !os(watchOS)
    private func startPhotosLoad(bundle: Bundle) {
        guard !photosLoaded, photoLoadTask == nil else { return }
        photoLoadTask = Task { @MainActor [weak self] in
            let p0 = CFAbsoluteTimeGetCurrent()
            let loadedStore = await Task.detached(priority: .userInitiated) {
                InscriptionPhotoStore.loadFromBundle(subdirectory: "Photos", bundle: bundle)
            }.value
            let photoMs = (CFAbsoluteTimeGetCurrent() - p0) * 1000
            guard let self else { return }
            self.photoStore = loadedStore
            self.photosLoaded = true
            self.photoLoadTask = nil
            // If inscriptions finished indexing before photos, attach thumbnail URLs now.
            if !self.allInscriptions.isEmpty && (!loadedStore.firstLocalPhotoURLByID.isEmpty || !loadedStore.thumbnailURLByID.isEmpty) {
                let firstLocal = loadedStore.firstLocalPhotoURLByID
                let thumbs = loadedStore.thumbnailURLByID
                let updated = self.allInscriptions.map { item -> IndexedInscription in
                    let hasLocal = firstLocal[item.id] != nil
                    let url = thumbs[item.id] ?? firstLocal[item.id]
                    if item.thumbnailURL != url || item.hasPhoto != hasLocal {
                        return item.withThumbnailURL(url, hasLocalPhoto: hasLocal)
                    }
                    return item
                }
                self.allInscriptions = updated
                var map: [String: IndexedInscription] = [:]
                map.reserveCapacity(updated.count)
                for item in updated { map[item.id] = item }
                self.inscriptionsById = map
                let rebuiltIndex = await Task.detached(priority: .userInitiated) {
                    RuneInscriptionIndex.build(from: updated)
                }.value
                self.runeInscriptionIndex = rebuiltIndex
                self.runeIndexVersion &+= 1
            }
            #if DEBUG
            fputs(
                String(
                    format: "PERF: photos ready count=%d photoIndex=%.1fms\n",
                    loadedStore.summary?.photoCount ?? 0,
                    photoMs
                ),
                stderr
            )
            #else
            _ = photoMs
            #endif
        }
    }

    private func startInscriptionsLoad(bundle: Bundle) {
        guard let engine else { return }
        guard inscriptionsLoadTask == nil else { return }
        inscriptionsLoading = true
        inscriptionsError = nil
        let wurda = engine.wurda

        inscriptionsLoadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.ensurePhotosLoaded(bundle: bundle)
            let photoURLs = self.photoStore.firstLocalPhotoURLByID
            let thumbURLs = self.photoStore.thumbnailURLByID
            let t0 = CFAbsoluteTimeGetCurrent()
            let outcome = await Task.detached(priority: .userInitiated) { () -> Result<([IndexedInscription], RuneInscriptionIndex, Double), Error> in
                let i0 = CFAbsoluteTimeGetCurrent()
                do {
                    let list = try wurda.inscriptions()
                    let indexed = InscriptionsCatalog.buildIndex(
                        from: list.inscriptions,
                        firstLocalPhotoURLByID: photoURLs,
                        thumbnailURLByID: thumbURLs
                    )
                    let runeIdx = RuneInscriptionIndex.build(from: indexed)
                    let indexMs = (CFAbsoluteTimeGetCurrent() - i0) * 1000
                    return .success((indexed, runeIdx, indexMs))
                } catch {
                    return .failure(error)
                }
            }.value

            switch outcome {
            case .success(let (indexed, runeIdx, indexMs)):
                self.allInscriptions = indexed
                var map: [String: IndexedInscription] = [:]
                map.reserveCapacity(indexed.count)
                for item in indexed {
                    map[item.id] = item
                }
                self.inscriptionsById = map
                self.runeInscriptionIndex = runeIdx
                self.runeIndexVersion &+= 1
                self.mapState.configure(
                    inscriptions: indexed,
                    facets: self.mapFacets,
                    photoIDs: Set(photoURLs.keys),
                    points: self.mapGeometryAndPoints?.points
                )
                if self.selectedInscriptionId == nil {
                    self.selectedInscriptionId = map["dr-42"]?.id ?? indexed.first?.id
                }
                #if DEBUG
                let totalMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000
                fputs(
                    String(
                        format: "PERF: inscriptions ready count=%d listAndIndex=%.1fms total=%.1fms\n",
                        indexed.count,
                        indexMs,
                        totalMs
                    ),
                    stderr
                )
                #else
                _ = t0
                _ = indexMs
                #endif
                // Enrich placeholder drawings off the main thread using authoritative material metadata
                // so every photo-less inscription matches its detail page exactly.
                Task.detached(priority: .utility) { [weak self] in
                    #if DEBUG
                    let p0 = CFAbsoluteTimeGetCurrent()
                    #endif
                    let overrides = InscriptionsCatalog.placeholderOverrides(for: indexed, using: wurda)
                    #if DEBUG
                    let pMs = (CFAbsoluteTimeGetCurrent() - p0) * 1000
                    fputs(
                        String(format: "PERF: placeholder enrichment updated=%d ms=%.1f\n", overrides.count, pMs),
                        stderr
                    )
                    #endif
                    guard !overrides.isEmpty else { return }
                    await MainActor.run { [weak self] in
                        guard let self else { return }
                        var updated = self.allInscriptions
                        for i in updated.indices {
                            let id = updated[i].id
                            if let kind = overrides[id], updated[i].placeholderKind != kind {
                                let item = updated[i].withPlaceholderKind(kind)
                                updated[i] = item
                                self.inscriptionsById[id] = item
                            }
                        }
                        self.allInscriptions = updated
                        self.placeholderEnrichmentVersion &+= 1
                        self.mapState.refreshItemsOnly(updated)
                    }
                }
            case .failure(let error):
                self.inscriptionsError = RunatalErrorFormatter.inscriptionsListMessage(for: error)
                // Clear handle so a subsequent ensureInscriptionsLoaded() can retry.
                self.inscriptionsLoadTask = nil
            }
            self.inscriptionsLoading = false
        }
    }
    #endif

    public func configure(with engine: RunatalEngine, photoFolderURL: URL? = nil) throws {
        let snapshot = try Self.buildSnapshot(from: engine.wurda)
        let loadedPhotoStore: InscriptionPhotoStore
        if let photoFolderURL {
            loadedPhotoStore = InscriptionPhotoStore.loadFromFolder(photoFolderURL)
        } else {
            loadedPhotoStore = .empty
        }
        let list = try engine.wurda.inscriptions()
        let indexed = InscriptionsCatalog.buildIndex(
            from: list.inscriptions,
            firstLocalPhotoURLByID: loadedPhotoStore.firstLocalPhotoURLByID,
            thumbnailURLByID: loadedPhotoStore.thumbnailURLByID
        )
        var map: [String: IndexedInscription] = [:]
        map.reserveCapacity(indexed.count)
        for item in indexed {
            map[item.id] = item
        }

        self.engine = engine
        self.scriptsById = snapshot.scriptsById
        self.runeBlocksById = snapshot.runeBlocksById
        self.runeSourcesById = snapshot.runeSourcesById
        self.kenningsByLetterId = snapshot.kenningsByLetterId
        self.kenningWorksById = snapshot.kenningWorksById
        self.poemSummaries = snapshot.poemSummaries
        self.loadedPoems = snapshot.loadedPoems
        self.poemSources = snapshot.poemSources
        self.allSources = snapshot.allSources
        self.runeNameSources = snapshot.runeNameSources
        self.packLicence = snapshot.packLicence
        self.na104Kennings = snapshot.na104Kennings
        self.icelandicParallels = snapshot.icelandicParallels
        self.runeLinkedInscriptionsById = snapshot.runeLinkedInscriptionsById
        self.coreInfo = snapshot.coreInfo
        self.photoStore = loadedPhotoStore
        self.allInscriptions = indexed
        self.inscriptionsById = map
        self.runeInscriptionIndex = RuneInscriptionIndex.build(from: indexed)
        self.runeIndexVersion &+= 1
        self.selectedInscriptionId = map["dr-42"]?.id ?? indexed.first?.id
        self.loadState = .ready
    }

    public func loadInscriptionDetail(_ idOrSignum: String) async throws -> InscriptionResult {
        if let cached = detailCache[idOrSignum] {
            return cached
        }
        guard let wurda = engine?.wurda else {
            throw RunatalLoadError.missingInscriptionPacks
        }
        let result = try await Task.detached(priority: .userInitiated) {
            try wurda.inscription(idOrSignum)
        }.value
        detailCache[idOrSignum] = result
        detailCache[result.id] = result
        return result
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

    public func resolvedStanzas(for block: RuneBlock) -> (own: [RuneStanzaEntry], related: [RuneStanzaEntry]) {
        RuneRelationsResolver.resolvedStanzas(for: block, in: runeBlocksById)
    }

    public func resolvedKennings(for block: RuneBlock) -> (own: [LoreKenning], related: [LoreKenning]) {
        RuneRelationsResolver.resolvedKennings(for: block, in: runeBlocksById)
    }

    public func presentedKennings(for block: RuneBlock) -> RuneKenningsPresentation {
        RuneKenningsPresenter.present(
            for: block,
            in: runeBlocksById,
            kenningsByLetterId: kenningsByLetterId,
            worksById: kenningWorksById
        )
    }

    public func derivedOriginLink(for block: RuneBlock) -> (link: RuneLinkSummary, base: RuneBlock)? {
        guard let rel = block.relatedRunes.first(where: { $0.kind == .derived && $0.direction == .outgoing }),
              let base = runeBlocksById[rel.letterId] else {
            return nil
        }
        return (rel, base)
    }

    public func inscriptionCount(for block: RuneBlock) -> Int {
        guard let runeChar = block.char, !runeChar.isEmpty else { return 0 }
        return runeInscriptionIndex.count(scriptId: block.scriptId, runeChar: runeChar)
    }

    public func topInscriptions(for block: RuneBlock, limit: Int = 3) -> [IndexedInscription] {
        runeInscriptionIndex.rankedExamples(for: block, limit: limit, inscriptionsById: inscriptionsById)
    }

    public func inscriptionsMentioning(letterId: String) -> [RuneInscriptionLink] {
        guard let block = runeBlocksById[letterId] else { return [] }
        var seen = Set<String>()
        var links: [RuneInscriptionLink] = []
        for ref in block.inscriptions {
            guard seen.insert(ref.inscriptionId).inserted else { continue }
            if let indexed = inscriptionsById[ref.inscriptionId] {
                let title = indexed.summary.findPlace.place ?? indexed.summary.objectTypeEn ?? indexed.signum
                links.append(
                    RuneInscriptionLink(
                        id: indexed.id,
                        signum: indexed.signum,
                        displayTitle: title,
                        metadataLine: indexed.metadataLine,
                        runesText: indexed.runesText,
                        cleanTransliteration: indexed.cleanTransliteration,
                        noRunesReason: indexed.noRunesReason,
                        isStaveless: indexed.isStaveless
                    )
                )
            } else if let preloaded = runeLinkedInscriptionsById[ref.inscriptionId] {
                links.append(preloaded)
            }
        }
        return links
    }

    public func path(for tab: AppTab) -> [AppRoute] {
        switch tab {
        case .runes: return runesPath
        case .poems: return poemsPath
        case .write: return writePath
        case .inscriptions: return inscriptionsPath
        case .more: return morePath
        }
    }

    public func setPath(_ newPath: [AppRoute], for tab: AppTab) {
        switch tab {
        case .runes: runesPath = newPath
        case .poems: poemsPath = newPath
        case .write: writePath = newPath
        case .inscriptions: inscriptionsPath = newPath
        case .more: morePath = newPath
        }
    }

    public func defaultSplitRoot(for tab: AppTab) -> AppRoute? {
        switch tab {
        case .runes:
            guard let id = selectedRuneId ?? letters(for: currentScriptId).first?.id else { return nil }
            return .rune(letterId: id)
        case .poems:
            guard let id = selectedPoemId ?? poemSummaries.first?.id else { return nil }
            return .poem(id: id, stanzaId: nil)
        case .inscriptions:
            guard let id = selectedInscriptionId ?? inscriptionsById["dr-42"]?.id ?? allInscriptions.first?.id else { return nil }
            return .inscription(id: id)
        case .write, .more:
            return nil
        }
    }

    public func syncSplitSelection(to route: AppRoute) {
        switch route {
        case .rune(let id):
            selectedRuneId = id
        case .poem(let id, _):
            selectedPoemId = id
        case .inscription(let id):
            selectedInscriptionId = id
        default:
            break
        }
    }

    public func selectSplitRoot(_ route: AppRoute, for tab: AppTab) {
        syncSplitSelection(to: route)
        setPath([route], for: tab)
    }

    public func push(_ route: AppRoute, on tab: AppTab? = nil, isSplitLayout: Bool = false) {
        let targetTab = tab ?? selectedTab
        var current = path(for: targetTab)
        if isSplitLayout && current.isEmpty, let root = defaultSplitRoot(for: targetTab) {
            current = [root]
        }
        guard current.last != route else { return }
        current.append(route)
        setPath(current, for: targetTab)
    }

    public func canGoBack(isSplitLayout: Bool, tab: AppTab? = nil) -> Bool {
        let targetTab = tab ?? selectedTab
        let current = path(for: targetTab)
        if isSplitLayout && (targetTab == .runes || targetTab == .poems || targetTab == .inscriptions) {
            return current.count > 1
        }
        return !current.isEmpty
    }

    @discardableResult
    public func goBack(isSplitLayout: Bool, tab: AppTab? = nil) -> Bool {
        let targetTab = tab ?? selectedTab
        guard canGoBack(isSplitLayout: isSplitLayout, tab: targetTab) else { return false }
        var current = path(for: targetTab)
        current.removeLast()
        setPath(current, for: targetTab)
        return true
    }

    public func popToRoot(for tab: AppTab) {
        setPath([], for: tab)
    }

    public func poemDisplayMode(for poemId: String) -> PoemDisplayMode {
        poemDisplayModes[poemId] ?? .both
    }

    public func setPoemDisplayMode(_ mode: PoemDisplayMode, for poemId: String) {
        poemDisplayModes[poemId] = mode
    }

    public var isWideLayoutActive = false

    public func handleLayoutChange(isWide: Bool) {
        let wasWide = isWideLayoutActive
        isWideLayoutActive = isWide
        if isWide && !wasWide {
            for tab in [AppTab.runes, .poems, .inscriptions] {
                if let first = path(for: tab).first {
                    syncSplitSelection(to: first)
                }
            }
        } else if !isWide && wasWide {
            let tab = selectedTab
            if (tab == .runes || tab == .poems || tab == .inscriptions),
               path(for: tab).isEmpty,
               let root = defaultSplitRoot(for: tab) {
                setPath([root], for: tab)
            }
        }
    }

    public func openInscription(id: String) {
        push(.inscription(id: id), isSplitLayout: isWideLayoutActive)
    }

    public func openRuneInscriptions(letterId: String) {
        push(.runeInscriptions(letterId: letterId), isSplitLayout: isWideLayoutActive)
    }

    public func write(
        text: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript = .longBranch,
        bindrunes: Bool = false
    ) throws -> WriteOutput {
        guard let wurda = engine?.wurda else {
            throw RunatalLoadError.missingRuneLorePack
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let primaryPairing = language.primaryPairing(oldNorseScript: oldNorseScript)
        let primaryScriptId = language.primaryScriptId(oldNorseScript: oldNorseScript)
        let useBindrunes = bindrunes && BindruneHelper.supportsBindrunes(scriptId: primaryScriptId)
        let primary = try wurda.write(WriteRequest(textOrId: trimmed, pairing: primaryPairing, trace: true, bindrunes: useBindrunes))
        var variants: [(label: String, scriptId: String, result: WriteResult)] = []
        for v in language.variantPairings(oldNorseScript: oldNorseScript) {
            let vBind = bindrunes && BindruneHelper.supportsBindrunes(scriptId: v.scriptId)
            if let vr = try? wurda.write(WriteRequest(textOrId: trimmed, pairing: v.pairingId, trace: false, bindrunes: vBind)) {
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

    public func readRunes(
        input: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript = .longBranch
    ) throws -> RunatalReadOutput {
        guard let wurda = engine?.wurda else {
            throw RunatalLoadError.missingRuneLorePack
        }
        return try RunatalReadService.read(
            input: input,
            language: language,
            oldNorseScript: oldNorseScript
        ) { chunk, pairing in
            try wurda.read(ReadRequest(runes: chunk, pairing: pairing))
        }
    }

    public func writeWithRecovery(
        text: String,
        language: WriteLanguage,
        oldNorseScript: OldNorseWriteScript = .longBranch,
        bindrunes: Bool = false
    ) -> RunatalPartialWriteOutput {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return RunatalPartialWriteOutput(output: nil, errorMessage: nil)
        }
        guard engine?.wurda != nil else {
            return RunatalPartialWriteOutput(output: nil, errorMessage: RunatalErrorFormatter.loadFailedMessage)
        }
        do {
            let out = try write(text: trimmed, language: language, oldNorseScript: oldNorseScript, bindrunes: bindrunes)
            return RunatalPartialWriteOutput(output: out, errorMessage: nil)
        } catch let we as WurdaError where we.code == .unmappedInput || we.code == .unknownCharacter {
            let msg = RunatalErrorFormatter.writeMessage(for: we)
            // Try writing the remaining text after stripping unmapped characters
            // so the user still gets runes for everything the engine can map.
            var remaining = trimmed
            var unmapped: [String] = []
            if let ch = we.details.character, !ch.isEmpty {
                unmapped.append(ch)
                remaining = remaining.replacingOccurrences(of: ch, with: "")
            }
            // Iteratively strip any additional unmapped characters up to 12 tries.
            var recovered: WriteOutput?
            for _ in 0..<12 {
                let cleaned = remaining.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { break }
                do {
                    recovered = try write(text: cleaned, language: language, oldNorseScript: oldNorseScript, bindrunes: bindrunes)
                    break
                } catch let nextErr as WurdaError where nextErr.code == .unmappedInput || nextErr.code == .unknownCharacter {
                    if let ch = nextErr.details.character, !ch.isEmpty, !unmapped.contains(ch) {
                        unmapped.append(ch)
                        remaining = remaining.replacingOccurrences(of: ch, with: "")
                    } else {
                        break
                    }
                } catch {
                    RunatalErrorFormatter.log(error, context: "write.recovery")
                    break
                }
            }
            let combinedMsg: String
            if unmapped.count > 1 {
                let list = unmapped.joined(separator: ", ")
                combinedMsg = "\(list) have no rune here."
            } else {
                combinedMsg = msg
            }
            return RunatalPartialWriteOutput(output: recovered, errorMessage: combinedMsg)
        } catch {
            return RunatalPartialWriteOutput(output: nil, errorMessage: RunatalErrorFormatter.writeMessage(for: error))
        }
    }

    public func openRune(letterId: String) {
        push(.rune(letterId: letterId), isSplitLayout: isWideLayoutActive)
    }

    public func openPoem(id: String, stanzaId: String? = nil) {
        push(.poem(id: id, stanzaId: stanzaId), isSplitLayout: isWideLayoutActive)
    }

    nonisolated public static func primaryNameEntry(for letter: ScriptLetter) -> ScriptLetterName? {
        let names = letter.names ?? []
        return names.first(where: { !($0.description ?? false) }) ?? names.first
    }

    nonisolated public static func primaryName(for letter: ScriptLetter) -> String {
        primaryNameEntry(for: letter)?.name ?? letter.translit
    }

    nonisolated public static func primaryNameEntry(for block: RuneBlock) -> ScriptLetterName? {
        block.names.first(where: { !($0.description ?? false) }) ?? block.names.first
    }

    nonisolated public static func primaryName(for block: RuneBlock) -> String {
        primaryNameEntry(for: block)?.name ?? block.translit
    }

    nonisolated public static func spokenName(for letter: ScriptLetter) -> String {
        let name = primaryName(for: letter).replacingOccurrences(of: "*", with: "")
        return "\(name), sound \(letter.translit)"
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
        let kenningsByLetterId: [String: [LoreKenning]]
        let kenningWorksById: [String: LoreWork]
        let poemSummaries: [LorePoemSummary]
        let loadedPoems: [String: LorePoem]
        let poemSources: [LoreWork]
        let allSources: [LoreWork]
        let runeNameSources: [String]
        let packLicence: String
        let na104Kennings: [NA104KenningEntry]
        let icelandicParallels: [(kenning: LoreKenning, runeName: String)]
        let runeLinkedInscriptionsById: [String: RuneInscriptionLink]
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
        var kenningsByLetter: [String: [LoreKenning]] = [:]
        var kenningWorks: [String: LoreWork] = [:]
        var referencedInscriptionIDs = Set<String>()
        for sid in RuneRelationsResolver.preferredScripts {
            guard let script = scriptsById[sid] else { continue }
            for letter in script.letters {
                if let res = try? wurda.rune(letter.id, script: sid), let blk = res.blocks.first {
                    blocks[blk.letterId] = blk
                    if !res.sources.isEmpty {
                        runeSources[blk.letterId] = res.sources
                    }
                    for ref in blk.inscriptions {
                        referencedInscriptionIDs.insert(ref.inscriptionId)
                    }
                }
                if let kRes = try? wurda.kennings(letter.id, script: sid, all: true) {
                    let matching = kRes.items.filter { $0.letterId == letter.id }
                    if !matching.isEmpty {
                        kenningsByLetter[letter.id] = matching
                    }
                    for w in kRes.sources {
                        kenningWorks[w.id] = w
                    }
                }
            }
        }

        // Preload only the inscriptions referenced directly by rune blocks so rune pages
        // show their links immediately without waiting for the full 6,690-row list.
        var linkedInscriptions: [String: RuneInscriptionLink] = [:]
        for insID in referencedInscriptionIDs {
            guard let ins = try? wurda.inscription(insID) else { continue }
            let cleanTranslit = InscriptionsFormatting.cleanRundataText(ins.transliteration)
            let trimmedRunes = ins.runes?.trimmingCharacters(in: .whitespacesAndNewlines)
            let runesText = (trimmedRunes?.isEmpty == false) ? trimmedRunes : nil
            let noRunesReason = runesText == nil
                ? InscriptionsFormatting.formatNoRunesReason(ins.runesReason)
                : nil
            let metadata = InscriptionsFormatting.displayMetadataLine(
                signum: ins.signum,
                objectTypeEn: ins.object.objectTypeEn,
                findPlace: ins.object.findPlace,
                datingText: ins.dating.text,
                lost: ins.object.lost
            )
            let title = ins.object.findPlace.place ?? ins.object.objectTypeEn ?? ins.signum
            linkedInscriptions[ins.id] = RuneInscriptionLink(
                id: ins.id,
                signum: ins.signum,
                displayTitle: title,
                metadataLine: metadata,
                runesText: runesText,
                cleanTransliteration: cleanTranslit,
                noRunesReason: noRunesReason,
                isStaveless: ins.runeVariant?.contains(where: { $0.contains("staveless") }) == true
            )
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

        let poemSourcesSorted = allWorksById.values.sorted { $0.id < $1.id }
        var combinedWorksById = allWorksById
        for w in kenningWorks.values {
            combinedWorksById[w.id] = w
        }
        for works in runeSources.values {
            for w in works {
                combinedWorksById[w.id] = w
            }
        }
        let allSourcesSorted = combinedWorksById.values.sorted { a, b in
            if a.author != b.author { return a.author < b.author }
            if a.year != b.year { return a.year < b.year }
            return a.id < b.id
        }

        var nameSourceLabels = Set<String>()
        for blk in blocks.values {
            for name in blk.names {
                let label = RuneGlossFormatter.scriptSourceLabel(for: name.source).trimmingCharacters(in: .whitespacesAndNewlines)
                if !label.isEmpty {
                    nameSourceLabels.insert(label)
                }
            }
        }

        return Snapshot(
            scriptsById: scriptsById,
            runeBlocksById: blocks,
            runeSourcesById: runeSources,
            kenningsByLetterId: kenningsByLetter,
            kenningWorksById: kenningWorks,
            poemSummaries: sortedSummaries,
            loadedPoems: loadedPoems,
            poemSources: poemSourcesSorted,
            allSources: allSourcesSorted,
            runeNameSources: nameSourceLabels.sorted(),
            packLicence: poemList.licence,
            na104Kennings: na104List,
            icelandicParallels: parallels,
            runeLinkedInscriptionsById: linkedInscriptions,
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
        if let tabRaw = value(after: "--tab") {
            if tabRaw == "finds" {
                selectedTab = .inscriptions
            } else if let tab = AppTab(rawValue: tabRaw) {
                selectedTab = tab
            }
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
        if let runeId = value(after: "--rune-inscriptions") {
            selectedTab = .runes
            runesPath = [.rune(letterId: runeId), .runeInscriptions(letterId: runeId)]
        }
        if let runeId = value(after: "--rune") {
            if let block = runeBlocksById[runeId] {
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
            selectedTab = .runes
            selectedRuneId = runeId
            runesPath = [.rune(letterId: runeId)]
        }
        if let poemId = value(after: "--poem") {
            selectedTab = .poems
            selectedPoemId = poemId
            poemsPath = [.poem(id: poemId, stanzaId: nil)]
        }
        if let insId = value(after: "--inscription") ?? value(after: "--find") {
            selectedTab = .inscriptions
            selectedInscriptionId = insId
            inscriptionsPath = [.inscription(id: insId)]
        }
        #if DEBUG
        if let q = value(after: "--inscriptions-query") {
            inscriptionsQuery = q
            debugInscriptionsQuery = q
        }
        #endif
        if args.contains("--inscriptions-photo-only") {
            inscriptionsPhotoOnly = true
            debugInscriptionsPhotoOnly = true
        }
        if let ageRaw = value(after: "--inscriptions-age"), let age = InscriptionAgeFilter(rawValue: ageRaw) {
            inscriptionsAge = age
            debugInscriptionsAge = age
        }
        #if !os(watchOS)
        if let viewRaw = value(after: "--inscriptions-view"), viewRaw == "map" {
            mapState.setViewModeTransient(.map)
        }
        if let regionSlug = value(after: "--inscriptions-region"), !regionSlug.isEmpty {
            mapState.filterState.regions = [regionSlug]
            mapState.recomputeFiltered(bumpFit: true)
        }
        #endif
        if let sec = value(after: "--more-section") {
            selectedTab = .more
            debugMoreSection = sec
            switch sec {
            case "sources": morePath = [.moreSources]
            case "keyboard": morePath = [.moreKeyboard]
            case "kennings": morePath = [.moreKennings]
            default: break
            }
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
