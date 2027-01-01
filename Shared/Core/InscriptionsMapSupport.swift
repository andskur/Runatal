import CoreGraphics
import Foundation
import OSLog
import Observation
import Wurda
import WurdaMapUI

private let mapDataLogger = Logger(subsystem: "Andskur.Runatal", category: "MapData")

/// Offline loader for Runatal's bundled `outline.json`, `points.json`, and `facets.json`.
/// Never loaded by the Watch app or keyboard extension.
public enum RunatalMapDataStore {
    public struct GeometryAndPoints: @unchecked Sendable {
        public let geometry: MapOutlineGeometry
        public let points: MapPointsFile

        public init(geometry: MapOutlineGeometry, points: MapPointsFile) {
            self.geometry = geometry
            self.points = points
        }
    }

    public static func loadFacets(
        from bundle: Bundle = .main,
        subdirectory: String? = "Map"
    ) -> InscriptionsFacetsFile? {
        guard let url = resourceURL(named: "facets", ext: "json", subdirectory: subdirectory, in: bundle) else {
            mapDataLogger.error("Missing bundled facets.json in subdirectory \(subdirectory ?? "<root>", privacy: .public)")
            return nil
        }
        return loadFacets(fromFile: url)
    }

    public static func loadFacets(fromFolder folderURL: URL) -> InscriptionsFacetsFile? {
        loadFacets(fromFile: folderURL.appendingPathComponent("facets.json"))
    }

    private static func loadFacets(fromFile url: URL) -> InscriptionsFacetsFile? {
        do {
            let data = try Data(contentsOf: url)
            return try MapDataLoader.loadFacets(from: data)
        } catch {
            mapDataLogger.error("Failed to load facets.json: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    public static func loadGeometryAndPoints(
        from bundle: Bundle = .main,
        subdirectory: String? = "Map"
    ) -> GeometryAndPoints? {
        guard let outlineURL = resourceURL(named: "outline", ext: "json", subdirectory: subdirectory, in: bundle),
              let pointsURL = resourceURL(named: "points", ext: "json", subdirectory: subdirectory, in: bundle) else {
            mapDataLogger.error("Missing bundled outline.json or points.json in subdirectory \(subdirectory ?? "<root>", privacy: .public)")
            return nil
        }
        return loadGeometryAndPoints(outlineURL: outlineURL, pointsURL: pointsURL)
    }

    public static func loadGeometryAndPoints(fromFolder folderURL: URL) -> GeometryAndPoints? {
        loadGeometryAndPoints(
            outlineURL: folderURL.appendingPathComponent("outline.json"),
            pointsURL: folderURL.appendingPathComponent("points.json")
        )
    }

    private static func loadGeometryAndPoints(outlineURL: URL, pointsURL: URL) -> GeometryAndPoints? {
        do {
            let outlineData = try Data(contentsOf: outlineURL)
            let pointsData = try Data(contentsOf: pointsURL)
            let geometry = try MapDataLoader.loadOutlineGeometry(from: outlineData)
            let points = try MapDataLoader.loadPoints(from: pointsData)
            return GeometryAndPoints(geometry: geometry, points: points)
        } catch {
            mapDataLogger.error("Failed to load outline.json or points.json: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func resourceURL(
        named name: String,
        ext: String,
        subdirectory: String?,
        in bundle: Bundle
    ) -> URL? {
        if let subdirectory,
           let url = bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory) {
            return url
        }
        return bundle.url(forResource: name, withExtension: ext)
    }
}

/// Maps `wurda-swift` inscription models into engine-agnostic `WurdaMapUI` inputs.
public enum RunatalMapInputMapper {
    public static func findPlace(from source: InscriptionFindPlace) -> MapFindPlace {
        let coords = source.coordinates.map { MapCoordinate(lat: $0.lat, lon: $0.lon) }
        return MapFindPlace(
            place: source.place,
            parish: source.parish,
            district: source.district,
            municipality: source.municipality,
            country: source.country,
            unknownProvenance: source.unknownProvenance ?? false,
            coordinates: coords
        )
    }

    public static func input(from summary: InscriptionSummary) -> MapInscriptionInput {
        let featured = InscriptionsFormatting.featuredTitles[summary.id]
        let combinedTitleEn: String? = {
            switch (featured, summary.titleEn) {
            case let (f?, t?) where !t.isEmpty: return "\(f) \(t)"
            case let (f?, _): return f
            case let (nil, t?): return t
            default: return nil
            }
        }()
        let searchableText: String = {
            var parts = [summary.transliteration]
            if let runes = summary.runes, !runes.isEmpty {
                parts.append(BindruneHelper.stripZWJ(runes))
            }
            return parts.joined(separator: " ")
        }()
        return MapInscriptionInput(
            id: summary.id,
            signum: summary.signum,
            corpus: InscriptionsCatalog.recordCorpus(for: summary),
            findPlace: findPlace(from: summary.findPlace),
            objectTypeEn: summary.objectTypeEn,
            titleEn: combinedTitleEn,
            titleDe: summary.titleDe,
            regionLabel: summary.regionLabel,
            transliteration: searchableText,
            runeVariant: summary.runeVariant ?? [],
            attestsCount: summary.attestsCount
        )
    }

    public static func input(from detail: InscriptionResult) -> MapInscriptionInput {
        MapInscriptionInput(
            id: detail.id,
            signum: detail.signum,
            corpus: detail.corpus ?? "",
            findPlace: findPlace(from: detail.object.findPlace),
            objectTypeEn: detail.object.objectTypeEn,
            titleEn: detail.titleEn,
            titleDe: detail.titleDe,
            regionLabel: nil,
            transliteration: detail.transliteration,
            runeVariant: detail.runeVariant ?? [],
            attestsCount: detail.tokens.filter { !$0.links.isEmpty }.count
        )
    }
}

/// Display mode for Runatal's Inscriptions screen (persisted after first start).
public enum RunatalInscriptionsViewMode: String, CaseIterable, Identifiable, Sendable {
    case list
    case map

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .list: return "List"
        case .map: return "Map"
        }
    }
}

/// Observable state powering List, Map, Filters, and back-navigation persistence in Runatal.
@MainActor
@Observable
public final class RunatalInscriptionsMapState {
    private let defaults: UserDefaults
    private let viewModeKey = "runatal.inscriptions.viewMode"
    private let persistsViewMode: Bool
    private var suppressPersistViewMode = false

    public var viewMode: RunatalInscriptionsViewMode {
        didSet {
            if persistsViewMode && !suppressPersistViewMode {
                defaults.set(viewMode.rawValue, forKey: viewModeKey)
            }
        }
    }

    public var query: String = "" {
        didSet {
            let cleaned = BindruneHelper.stripZWJ(query)
            if filterState.query != cleaned {
                filterState.query = cleaned
                // Never bump fitTrigger while typing.
                recomputeFiltered(bumpFit: false)
            }
        }
    }

    public var selectedAge: InscriptionAgeFilter = .all
    public var runeFilterId: String?
    public var filterState = InscriptionsFilterState()
    public var showUnmappedOnly: Bool = false

    public var camera: MapCamera?
    public var viewportSize: CGSize = .zero
    public var viewportBottomInset: CGFloat = 0
    public var selectedSpotKey: String?
    public var highlightedSpotKey: String?
    public var focusSpotKey: String?
    public var sheetExpanded: Bool = false
    public var fitTrigger: Int = 0
    public var lastSheetScrollID: String?
    public var pendingFocusInscriptionID: String?
    public var showingDetailOverMap: Bool = false
    public var clearedFiltersNotice: String?

    public private(set) var allInscriptions: [IndexedInscription] = []
    public private(set) var itemsByID: [String: IndexedInscription] = [:]
    public private(set) var inputsByID: [String: MapInscriptionInput] = [:]
    public private(set) var preparedInscriptions: [PreparedMapInscription] = []
    public private(set) var filteredInscriptions: [IndexedInscription] = []
    public private(set) var facetCounts = InscriptionsFacetCounts()
    public private(set) var pointsByID: [String: ResolvedInscriptionPoint] = [:]
    public private(set) var spots: [MapSpot] = []
    public private(set) var unmappedInscriptions: [IndexedInscription] = []
    public private(set) var hasFacets: Bool = false
    public private(set) var hasPoints: Bool = false

    private var activeFacets: InscriptionsFacetsFile?
    private var activePhotoIDs: Set<String> = []
    private var activePoints: MapPointsFile?
    private var activeRuneIDs: Set<String>?
    private var focusedJumpBounds: MapBounds?
    private var lastPreparedSignature: String = ""

    public init(defaults: UserDefaults = .standard, persistsViewMode: Bool = true, initialViewMode: RunatalInscriptionsViewMode? = nil) {
        self.defaults = defaults
        self.persistsViewMode = persistsViewMode
        if let initialViewMode {
            self.viewMode = initialViewMode
        } else if persistsViewMode,
                  let raw = defaults.string(forKey: self.viewModeKey),
                  let mode = RunatalInscriptionsViewMode(rawValue: raw) {
            self.viewMode = mode
        } else {
            self.viewMode = .list
        }
    }

    public var isWithPhotoOn: Bool {
        filterState.more.contains("photo")
    }

    /// Count of active filters inside the Filters sheet/panel (excludes standalone "With photo" chip).
    public var activePanelFacetCount: Int {
        filterState.regions.count
            + filterState.objects.count
            + filterState.materials.count
            + filterState.runes.count
            + filterState.more.filter { $0 != "photo" }.count
    }

    public var hasAnyFilter: Bool {
        activePanelFacetCount > 0
            || isWithPhotoOn
            || selectedAge != .all
            || runeFilterId != nil
            || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var selectedSpot: MapSpot? {
        guard let selectedSpotKey else { return nil }
        return spots.first(where: { $0.key == selectedSpotKey })
    }

    public var listInscriptions: [IndexedInscription] {
        showUnmappedOnly ? unmappedInscriptions : filteredInscriptions
    }

    public var inViewInscriptions: [IndexedInscription] {
        guard hasPoints, let camera, viewportSize.width > 0, viewportSize.height > 0 else {
            return filteredInscriptions
        }
        let bounds = MapProjection.visibleMapBounds(
            camera: camera,
            width: Double(viewportSize.width),
            height: Double(viewportSize.height),
            bottomInset: Double(viewportBottomInset)
        )
        return filteredInscriptions.filter { item in
            guard let pt = pointsByID[item.id] else { return false }
            return pt.x >= bounds.minX && pt.x <= bounds.maxX && pt.y >= bounds.minY && pt.y <= bounds.maxY
        }
    }

    public var mapListInscriptions: [IndexedInscription] {
        if let spot = selectedSpot {
            return spot.activeIds.compactMap { itemsByID[$0] }
        }
        return inViewInscriptions
    }

    public var fitBounds: MapBounds {
        if let focusedJumpBounds {
            return focusedJumpBounds
        }
        var pts: [MapPointXY] = []
        pts.reserveCapacity(filteredInscriptions.count)
        for item in filteredInscriptions {
            if let pt = pointsByID[item.id] {
                pts.append(MapPointXY(x: pt.x, y: pt.y))
            }
        }
        if pts.isEmpty {
            return MapProjection.defaultNordicBounds
        }
        return MapProjection.computeBounds(pts) ?? MapProjection.defaultNordicBounds
    }

    public func configure(
        inscriptions: [IndexedInscription],
        facets: InscriptionsFacetsFile?,
        photoIDs: Set<String>,
        points: MapPointsFile?,
        runeFilterId: String? = nil,
        runeInscriptionIDs: Set<String>? = nil,
        forceReindex: Bool = false
    ) {
        let countChanged = allInscriptions.count != inscriptions.count
        allInscriptions = inscriptions

        var byID: [String: IndexedInscription] = [:]
        byID.reserveCapacity(inscriptions.count)
        for item in inscriptions {
            byID[item.id] = item
        }
        itemsByID = byID

        if countChanged || inputsByID.count != inscriptions.count || forceReindex {
            var mapped: [String: MapInscriptionInput] = [:]
            mapped.reserveCapacity(inscriptions.count)
            for item in inscriptions {
                mapped[item.id] = RunatalMapInputMapper.input(from: item.summary)
            }
            inputsByID = mapped
        }

        if let facets {
            activeFacets = facets
            hasFacets = true
        }
        activePhotoIDs = photoIDs

        if let runeFilterId {
            self.runeFilterId = runeFilterId
            self.activeRuneIDs = runeInscriptionIDs
        } else if self.runeFilterId == nil {
            self.activeRuneIDs = nil
        }

        let sig = "\(inscriptions.count)|\(activeFacets?.entries.count ?? 0)|\(activePhotoIDs.count)|\(forceReindex)"
        if sig != lastPreparedSignature || preparedInscriptions.isEmpty {
            lastPreparedSignature = sig
            let orderedInputs = allInscriptions.compactMap { inputsByID[$0.id] }
            preparedInscriptions = InscriptionsFilterEngine.prepareInscriptions(
                orderedInputs,
                facets: activeFacets,
                photoIds: activePhotoIDs
            )
        }

        if let points, (!hasPoints || activePoints?.version != points.version || countChanged || pointsByID.isEmpty) {
            activePoints = points
            hasPoints = true
            resolveAllPoints()
        }

        recomputeFiltered(bumpFit: false)
        applyPendingFocusIfPossible()
    }

    /// Lightweight update when background placeholder enrichment modifies rows without changing filters or geometry.
    public func refreshItemsOnly(_ inscriptions: [IndexedInscription]) {
        guard inscriptions.count == allInscriptions.count else { return }
        allInscriptions = inscriptions
        var byID: [String: IndexedInscription] = [:]
        byID.reserveCapacity(inscriptions.count)
        for item in inscriptions {
            byID[item.id] = item
        }
        itemsByID = byID
        filteredInscriptions = filteredInscriptions.compactMap { byID[$0.id] }
        unmappedInscriptions = unmappedInscriptions.compactMap { byID[$0.id] }
    }

    public func updateFacets(_ facets: InscriptionsFacetsFile?) {
        guard let facets else { return }
        if hasFacets && activeFacets?.entries.count == facets.entries.count { return }
        activeFacets = facets
        hasFacets = true
        rebuildPreparedAndRecompute(bumpFit: false)
    }

    public func updatePhotoIDs(_ photoIDs: Set<String>) {
        guard activePhotoIDs != photoIDs else { return }
        activePhotoIDs = photoIDs
        rebuildPreparedAndRecompute(bumpFit: false)
    }

    public func updatePoints(_ points: MapPointsFile?) {
        guard let points else { return }
        if hasPoints && activePoints?.version == points.version && !pointsByID.isEmpty { return }
        activePoints = points
        hasPoints = true
        resolveAllPoints()
        rebuildSpotsAndUnmapped()
        applyPendingFocusIfPossible()
    }

    public func setRuneFilter(id: String?, inscriptionIDs: Set<String>?) {
        guard runeFilterId != id || activeRuneIDs != inscriptionIDs else { return }
        runeFilterId = id
        activeRuneIDs = inscriptionIDs
        selectedSpotKey = nil
        focusSpotKey = nil
        focusedJumpBounds = nil
        showUnmappedOnly = false
        recomputeFiltered(bumpFit: true)
    }

    public func selectAge(_ age: InscriptionAgeFilter) {
        guard selectedAge != age else { return }
        selectedAge = age
        selectedSpotKey = nil
        focusSpotKey = nil
        focusedJumpBounds = nil
        showUnmappedOnly = false
        recomputeFiltered(bumpFit: true)
    }

    public func toggleWithPhoto() {
        filterState.toggle(.more, value: "photo")
        selectedSpotKey = nil
        focusSpotKey = nil
        focusedJumpBounds = nil
        recomputeFiltered(bumpFit: true)
    }

    public func applyPanelFilters(_ next: InscriptionsFilterState) {
        var merged = next
        merged.query = BindruneHelper.stripZWJ(query)
        merged.word = runeFilterId
        filterState = merged
        selectedSpotKey = nil
        focusSpotKey = nil
        focusedJumpBounds = nil
        showUnmappedOnly = false
        recomputeFiltered(bumpFit: true)
    }

    public func clearAllFiltersAndSearch() {
        filterState.clearFacets(keepingPhoto: false)
        selectedAge = .all
        runeFilterId = nil
        activeRuneIDs = nil
        query = ""
        filterState.query = ""
        filterState.word = nil
        focusedJumpBounds = nil
        showUnmappedOnly = false
        selectedSpotKey = nil
        focusSpotKey = nil
        recomputeFiltered(bumpFit: true)
    }

    public func setViewModeTransient(_ mode: RunatalInscriptionsViewMode) {
        suppressPersistViewMode = true
        viewMode = mode
        suppressPersistViewMode = false
    }

    public func selectSpot(_ spot: MapSpot?) {
        selectedSpotKey = spot?.key
        focusSpotKey = spot?.key
        if spot != nil {
            sheetExpanded = true
        }
    }

    public func clearSelectedSpot() {
        selectedSpotKey = nil
        focusSpotKey = nil
    }

    public func openUnmappedInList() {
        showUnmappedOnly = true
        viewMode = .list
        selectedSpotKey = nil
        focusSpotKey = nil
        showingDetailOverMap = false
    }

    public func showAllFromUnmapped() {
        showUnmappedOnly = false
    }

    public func requestOpenMapForInscription(_ targetID: String) {
        setViewModeTransient(.map)
        showingDetailOverMap = false
        showUnmappedOnly = false
        selectedSpotKey = nil
        focusSpotKey = nil
        focusedJumpBounds = nil

        // Keep existing filters when the target inscription is already visible under them.
        // Only clear conflicting filters if the target would otherwise be hidden, and inform the user.
        if !allInscriptions.isEmpty {
            let currentlyVisible = filteredInscriptions.contains(where: { $0.id == targetID })
            if !currentlyVisible && hasAnyFilter {
                let signum = itemsByID[targetID]?.signum ?? targetID
                query = ""
                filterState.query = ""
                filterState.clearFacets(keepingPhoto: false)
                selectedAge = .all
                runeFilterId = nil
                activeRuneIDs = nil
                filterState.word = nil
                clearedFiltersNotice = "Cleared filters to show \(signum)."
            } else {
                clearedFiltersNotice = nil
            }
        } else {
            clearedFiltersNotice = nil
        }

        pendingFocusInscriptionID = targetID
        recomputeFiltered(bumpFit: true)
        applyPendingFocusIfPossible()
    }

    public func spotKey(forInscriptionID id: String) -> String? {
        guard let pt = pointsByID[id] else { return nil }
        return MapClustering.spotKeyForCoords(lat: pt.lat, lon: pt.lon)
    }

    private func rebuildPreparedAndRecompute(bumpFit: Bool) {
        guard !allInscriptions.isEmpty else { return }
        lastPreparedSignature = "\(allInscriptions.count)|\(activeFacets?.entries.count ?? 0)|\(activePhotoIDs.count)|false"
        let orderedInputs = allInscriptions.compactMap { inputsByID[$0.id] }
        preparedInscriptions = InscriptionsFilterEngine.prepareInscriptions(
            orderedInputs,
            facets: activeFacets,
            photoIds: activePhotoIDs
        )
        recomputeFiltered(bumpFit: bumpFit)
    }

    private func resolveAllPoints() {
        guard let activePoints else { return }
        var resolved: [String: ResolvedInscriptionPoint] = [:]
        resolved.reserveCapacity(allInscriptions.count)
        for item in allInscriptions {
            if let pt = MapDataLoader.resolveInscriptionPoint(
                id: item.id,
                findPlace: RunatalMapInputMapper.findPlace(from: item.summary.findPlace),
                pointsData: activePoints
            ) {
                resolved[item.id] = pt
            }
        }
        pointsByID = resolved
    }

    private func applyPendingFocusIfPossible() {
        guard let targetID = pendingFocusInscriptionID else { return }
        guard let pt = pointsByID[targetID] else {
            if hasPoints {
                pendingFocusInscriptionID = nil
            }
            return
        }
        let key = MapClustering.spotKeyForCoords(lat: pt.lat, lon: pt.lon)
        selectedSpotKey = key
        focusSpotKey = key
        sheetExpanded = true
        focusedJumpBounds = MapBounds(
            minX: pt.x - 160,
            minY: pt.y - 120,
            maxX: pt.x + 160,
            maxY: pt.y + 120
        )
        camera = MapCamera(cx: pt.x, cy: pt.y, zoom: max(camera?.zoom ?? 2.2, 2.2))
        fitTrigger += 1
        pendingFocusInscriptionID = nil
    }

    public func recomputeFiltered(bumpFit: Bool) {
        guard !preparedInscriptions.isEmpty else {
            filteredInscriptions = []
            facetCounts = InscriptionsFacetCounts()
            spots = []
            unmappedInscriptions = []
            return
        }

        let effectiveAge: InscriptionAgeFilter = runeFilterId != nil ? .all : selectedAge
        let agePredicate: ((MapInscriptionInput) -> Bool)? = effectiveAge == .all ? nil : { input in
            InscriptionAgeFilter.age(forCorpus: input.corpus) == effectiveAge
        }

        var evalState = filterState
        evalState.age = .all
        evalState.query = BindruneHelper.stripZWJ(query)
        evalState.word = runeFilterId

        let result = InscriptionsFilterEngine.evaluate(
            prepared: preparedInscriptions,
            state: evalState,
            wordIds: runeFilterId != nil ? (activeRuneIDs ?? Set()) : nil,
            agePredicate: agePredicate
        )

        facetCounts = result.counts
        filteredInscriptions = result.filtered.compactMap { itemsByID[$0.id] }
        rebuildSpotsAndUnmapped()

        if let selectedSpotKey, !spots.contains(where: { $0.key == selectedSpotKey }) {
            self.selectedSpotKey = nil
            self.focusSpotKey = nil
        }

        if bumpFit {
            fitTrigger += 1
        }
    }

    private func rebuildSpotsAndUnmapped() {
        var missing: [IndexedInscription] = []
        var activeInputs: [MapInscriptionInput] = []
        activeInputs.reserveCapacity(filteredInscriptions.count)

        for item in filteredInscriptions {
            if let input = inputsByID[item.id] {
                activeInputs.append(input)
            }
            if pointsByID[item.id] == nil {
                missing.append(item)
            }
        }
        unmappedInscriptions = missing
        if hasPoints {
            spots = MapClustering.groupIntoSpots(
                activeInscriptions: activeInputs,
                earlierInscriptions: [],
                pointsById: pointsByID
            )
        } else {
            spots = []
        }
    }
}
