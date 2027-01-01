#if os(iOS) || os(macOS)
import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI
import WurdaMapUI

/// List / Map segmented toggle matching the mockup and `wurda-dictionary-ui`.
public struct RunatalInscriptionsViewModeSwitch: View {
    @Binding public var selection: RunatalInscriptionsViewMode

    public init(selection: Binding<RunatalInscriptionsViewMode>) {
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(RunatalInscriptionsViewMode.allCases) { mode in
                let active = selection == mode
                Button {
                    selection = mode
                } label: {
                    Text(mode.title)
                        .font(WurdaTypography.small.weight(active ? .semibold : .regular))
                        .foregroundStyle(active ? WurdaColor.textPrimary : WurdaColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(
                            Capsule(style: .continuous)
                                .fill(active ? WurdaColor.bgCard : Color.clear)
                        )
                        .shadow(color: active ? Color.black.opacity(0.06) : Color.clear, radius: 1.5, y: 1)
                }
                .buttonStyle(.plain)
                .frame(minWidth: 48, minHeight: 34)
                .contentShape(Rectangle())
                .accessibilityIdentifier("inscriptions-view-mode-\(mode.rawValue)")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            Capsule(style: .continuous)
                .fill(WurdaColor.bgSurface)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(WurdaColor.border, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }
}

/// Interactive map pane with draggable bottom sheet (compact / iPhone) or pure map (split / iPad + Mac).
public struct RunatalInscriptionsMapPane<RowContent: View>: View {
    @Environment(RunatalStore.self) private var store
    @Bindable public var mapState: RunatalInscriptionsMapState
    public let geometry: MapOutlineGeometry?
    public let mapLoadFailed: Bool
    public let showBottomSheet: Bool
    public let onSelectInscription: (IndexedInscription) -> Void
    @ViewBuilder public let rowContent: (IndexedInscription) -> RowContent

    @State private var dragTranslation: CGFloat = 0

    public init(
        mapState: RunatalInscriptionsMapState,
        geometry: MapOutlineGeometry?,
        mapLoadFailed: Bool,
        showBottomSheet: Bool,
        onSelectInscription: @escaping (IndexedInscription) -> Void,
        @ViewBuilder rowContent: @escaping (IndexedInscription) -> RowContent
    ) {
        self.mapState = mapState
        self.geometry = geometry
        self.mapLoadFailed = mapLoadFailed
        self.showBottomSheet = showBottomSheet
        self.onSelectInscription = onSelectInscription
        self.rowContent = rowContent
    }

    public var body: some View {
        GeometryReader { proxy in
            let containerHeight = max(proxy.size.height, 300)
            let collapsedHeight: CGFloat = 68
            let expandedHeight: CGFloat = min(containerHeight * 0.56, 460)
            let sheetHeight: CGFloat = showBottomSheet
                ? (mapState.sheetExpanded ? expandedHeight : collapsedHeight)
                : 0
            let adjustedHeight: CGFloat = showBottomSheet
                ? min(max(collapsedHeight, sheetHeight - dragTranslation), containerHeight * 0.78)
                : 0

            ZStack(alignment: .bottom) {
                if mapLoadFailed {
                    ContentUnavailableView(
                        "Map unavailable",
                        systemImage: "map",
                        description: Text("The offline map data could not be opened.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WurdaColor.bgPage)
                } else if let geometry {
                    WurdaInteractiveMapView(
                        geometry: geometry,
                        spots: mapState.spots,
                        inscriptionsById: mapState.inputsByID,
                        fitBounds: mapState.fitBounds,
                        fitTrigger: mapState.fitTrigger,
                        camera: Binding(
                            get: { mapState.camera },
                            set: { mapState.camera = $0 }
                        ),
                        selectedSpotKey: mapState.selectedSpotKey,
                        highlightedSpotKey: mapState.highlightedSpotKey,
                        focusSpotKey: mapState.focusSpotKey,
                        focusBottomOffset: showBottomSheet && mapState.sheetExpanded ? adjustedHeight : 0,
                        fitBottomInset: showBottomSheet ? collapsedHeight : 0,
                        findsInViewCount: mapState.inViewInscriptions.count,
                        onCameraChange: { cam, size in
                            mapState.camera = cam
                            mapState.viewportSize = size
                            mapState.viewportBottomInset = showBottomSheet ? collapsedHeight : 0
                        },
                        onSelectSpot: { spot in
                            mapState.selectSpot(spot)
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear {
                        mapState.viewportBottomInset = showBottomSheet ? collapsedHeight : 0
                    }
                    .onChange(of: showBottomSheet) { _, isShown in
                        mapState.viewportBottomInset = isShown ? collapsedHeight : 0
                    }
                } else {
                    VStack(spacing: WurdaSpace.s3) {
                        ProgressView()
                        Text("Loading map")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WurdaColor.bgPage)
                }

                // Empty-result overlay when filters/search match zero inscriptions.
                if mapState.filteredInscriptions.isEmpty && !mapState.allInscriptions.isEmpty {
                    VStack(spacing: WurdaSpace.s3) {
                        Text(WurdaMapCopy.noInscriptionsMatch)
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        Button("Clear all") {
                            mapState.clearAllFiltersAndSearch()
                        }
                        .buttonStyle(WurdaPrimaryButtonStyle())
                        .accessibilityIdentifier("map-empty-clear-all")
                    }
                    .padding(WurdaSpace.s4)
                    .background(
                        RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                            .fill(WurdaColor.bgCard)
                            .shadow(color: Color.black.opacity(0.12), radius: 10, y: 4)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                            .stroke(WurdaColor.border, lineWidth: 1)
                    )
                    .padding(.bottom, showBottomSheet ? adjustedHeight + WurdaSpace.s4 : WurdaSpace.s6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }

                if showBottomSheet {
                    bottomSheet(height: adjustedHeight, collapsedHeight: collapsedHeight)
                }
            }
        }
    }

    private func bottomSheet(height: CGFloat, collapsedHeight: CGFloat) -> some View {
        let rows = mapState.mapListInscriptions
        let spot = mapState.selectedSpot
        let unmappedCount = mapState.unmappedInscriptions.count
        let placeTitle = spot.map {
            MapClustering.spotDisplayName(spot: $0, inscriptionsById: mapState.inputsByID)
        }

        return VStack(spacing: 0) {
            // Drag handle + toggle header (Close button kept as a sibling for VoiceOver and tap isolation).
            VStack(spacing: 6) {
                Capsule(style: .continuous)
                    .fill(WurdaColor.border)
                    .frame(width: 36, height: 4)
                    .padding(.top, 8)

                HStack(alignment: .center, spacing: WurdaSpace.s2) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            mapState.sheetExpanded.toggle()
                        }
                    } label: {
                        HStack(alignment: .center, spacing: WurdaSpace.s2) {
                            VStack(alignment: .leading, spacing: 1) {
                                if let placeTitle, let spot {
                                    Text(placeTitle)
                                        .font(WurdaTypography.bodySemibold)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                        .lineLimit(1)
                                    Text(WurdaMapCopy.findsHere(spot.activeIds.count))
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .lineLimit(1)
                                } else {
                                    Text(WurdaMapCopy.findsInView(mapState.inViewInscriptions.count))
                                        .font(WurdaTypography.bodySemibold)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                        .lineLimit(1)
                                    if !mapState.sheetExpanded {
                                        Text(WurdaMapCopy.tapToSeeList)
                                            .font(WurdaTypography.small)
                                            .foregroundStyle(WurdaColor.textSecondary)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            Spacer(minLength: WurdaSpace.s2)
                            if spot == nil {
                                Image(systemName: mapState.sheetExpanded ? "chevron.down" : "chevron.up")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .frame(width: 28, height: 28)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("map-sheet-toggle")

                    if spot != nil {
                        Button {
                            mapState.clearSelectedSpot()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(WurdaColor.textMuted)
                                .frame(width: WurdaLayout.minTouchTarget, height: WurdaLayout.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close selected place")
                    }
                }
                .padding(.horizontal, WurdaSpace.s4)
                .padding(.bottom, 10)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        dragTranslation = value.translation.height
                    }
                    .onEnded { value in
                        let dy = value.translation.height
                        dragTranslation = 0
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if dy < -32 {
                                mapState.sheetExpanded = true
                            } else if dy > 32 {
                                mapState.sheetExpanded = false
                            }
                        }
                    }
            )

            if height > collapsedHeight + 12 {
                Divider()
                    .overlay(WurdaColor.border)

                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(rows) { item in
                                Button {
                                    mapState.lastSheetScrollID = item.id
                                    onSelectInscription(item)
                                } label: {
                                    rowContent(item)
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                                .accessibilityIdentifier("map-sheet-row-\(item.id)")

                                Divider()
                                    .overlay(WurdaColor.border.opacity(0.6))
                                    .padding(.leading, WurdaSpace.s4 + 60 + WurdaSpace.s3)
                            }

                            if unmappedCount > 0 && spot == nil {
                                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                                    Text(WurdaMapCopy.missingFromMap(unmappedCount))
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Button("See the list") {
                                        mapState.openUnmappedInList()
                                    }
                                    .font(WurdaTypography.small.weight(.semibold))
                                    .foregroundStyle(WurdaColor.accent)
                                    .frame(minHeight: WurdaLayout.minTouchTarget)
                                    .buttonStyle(.plain)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, WurdaSpace.s4)
                                .padding(.vertical, WurdaSpace.s3)
                            }
                        }
                    }
                    .onAppear {
                        if let scrollID = mapState.lastSheetScrollID,
                           rows.contains(where: { $0.id == scrollID }) {
                            reader.scrollTo(scrollID, anchor: .top)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: height, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 16,
                topTrailingRadius: 16,
                style: .continuous
            )
            .fill(WurdaColor.bgCard)
            .shadow(color: Color.black.opacity(0.14), radius: 10, y: -2)
        )
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: 16,
                topTrailingRadius: 16,
                style: .continuous
            )
            .stroke(WurdaColor.border, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("map-bottom-sheet")
    }
}

/// Small non-interactive "Where it was found" card with up to four nearby finds on Runatal's find page.
public struct RunatalWhereFoundMapCardView: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.wurdaAccent) private var accent

    public let inscription: InscriptionResult
    public let onOpenInscription: (String) -> Void

    @State private var geometryAndPoints: RunatalMapDataStore.GeometryAndPoints?
    @State private var selfPoint: ResolvedInscriptionPoint?
    @State private var spots: [MapSpot] = []
    @State private var fitBounds: MapBounds?
    @State private var nearby: [NearbyMapFind] = []
    @State private var loaded = false
    @State private var mapUnavailable = false

    public init(
        inscription: InscriptionResult,
        onOpenInscription: @escaping (String) -> Void
    ) {
        self.inscription = inscription
        self.onOpenInscription = onOpenInscription
    }

    public var body: some View {
        // Keep .task(id:) attached to a concrete ZStack so SwiftUI always triggers it even before loaded == true.
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            if loaded {
                SectionCard(title: "Where it was found") {
                    if let geometryAndPoints, let selfPoint, let fitBounds {
                        VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                            WurdaMiniMapView(
                                geometry: geometryAndPoints.geometry,
                                spots: spots,
                                fitBounds: fitBounds,
                                selectedSpotKey: MapClustering.spotKeyForCoords(lat: selfPoint.lat, lon: selfPoint.lon),
                                minSpan: 260,
                                paddingPx: 20,
                                accessibilityText: "Map showing where \(inscription.signum) was found.",
                                onTap: {
                                    store.openMapForInscription(id: inscription.id)
                                }
                            )
                            .frame(height: 210)
                            .clipShape(RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                    .stroke(WurdaColor.border, lineWidth: 1)
                            )
                            .accessibilityIdentifier("find-where-found-map")

                            if selfPoint.origin == .townOrSite {
                                Text(WurdaMapCopy.townOrSiteNote)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if !nearby.isEmpty {
                                Text("Found nearby")
                                    .font(WurdaTypography.small.weight(.semibold))
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .padding(.top, WurdaSpace.s1)
                                    .accessibilityAddTraits(.isHeader)

                                VStack(spacing: 0) {
                                    ForEach(Array(nearby.enumerated()), id: \.element.id) { idx, item in
                                        if let indexed = store.inscriptionsById[item.inscription.id] {
                                            nearbyRow(indexed, point: item.point)
                                            if idx < nearby.count - 1 {
                                                Divider().overlay(WurdaColor.border)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } else if mapUnavailable {
                        Text("Map data unavailable.")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(WurdaMapCopy.unknownSpotNote)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .task(id: inscription.id) {
            await loadMapData()
        }
    }

    private func nearbyRow(_ item: IndexedInscription, point: ResolvedInscriptionPoint) -> some View {
        let isTownOrSite = point.origin == .townOrSite
        return Button {
            onOpenInscription(item.id)
        } label: {
            HStack(alignment: .center, spacing: WurdaSpace.s2) {
                if isTownOrSite {
                    Circle()
                        .stroke(accent.accent, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
                        .frame(width: 10, height: 10)
                        .accessibilityLabel("Town or site location")
                }

                InscriptionRowThumbnailView(
                    fileURL: item.thumbnailURL,
                    placeholderKind: item.placeholderKind,
                    size: 50
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.signum)
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                    if !item.metadataLine.isEmpty {
                        Text(item.metadataLine)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .lineLimit(1)
                    }
                    if let runes = item.runesText, !runes.isEmpty {
                        let glyph = item.isStaveless ? StavelessFont.displayText(runes) : runes
                        Text(glyph)
                            .runatalRunicFont(
                                scriptId: item.isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                                baseSize: 16,
                                relativeTo: .body
                            )
                            .foregroundStyle(WurdaColor.textPrimary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, WurdaSpace.s2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("find-nearby-row-\(item.id)")
    }

    private func loadMapData() async {
        async let gpTask = store.ensureMapGeometryAndPointsLoaded()
        async let insTask: Void = store.ensureInscriptionsLoaded()
        let (gp, _) = await (gpTask, insTask)
        guard !Task.isCancelled else { return }

        geometryAndPoints = gp
        guard let gp else {
            selfPoint = nil
            spots = []
            nearby = []
            fitBounds = nil
            mapUnavailable = true
            loaded = true
            return
        }
        mapUnavailable = false

        let selfInput = RunatalMapInputMapper.input(from: inscription)
        guard let resolvedSelf = MapDataLoader.resolveInscriptionPoint(
            id: selfInput.id,
            findPlace: selfInput.findPlace,
            pointsData: gp.points
        ) else {
            selfPoint = nil
            spots = []
            nearby = []
            fitBounds = nil
            loaded = true
            return
        }

        let all = store.allInscriptions
        let cachedPoints = store.mapState.pointsByID
        let targetID = inscription.id
        let computed = await Task.detached(priority: .userInitiated) { () -> (spots: [MapSpot], nearby: [NearbyMapFind]) in
            var others: [MapInscriptionInput] = []
            var ptsByID: [String: ResolvedInscriptionPoint] = [:]
            others.reserveCapacity(all.count)
            ptsByID.reserveCapacity(all.count)

            for item in all where item.id != targetID {
                let mapped = RunatalMapInputMapper.input(from: item.summary)
                let pt: ResolvedInscriptionPoint?
                if let cached = cachedPoints[item.id] {
                    pt = cached
                } else {
                    pt = MapDataLoader.resolveInscriptionPoint(
                        id: mapped.id,
                        findPlace: mapped.findPlace,
                        pointsData: gp.points
                    )
                }
                guard let pt else { continue }
                ptsByID[item.id] = pt
                others.append(mapped)
            }

            let selfKey = MapClustering.spotKeyForCoords(lat: resolvedSelf.lat, lon: resolvedSelf.lon)
            let selfSpot = MapSpot(
                key: selfKey,
                lat: resolvedSelf.lat,
                lon: resolvedSelf.lon,
                x: resolvedSelf.x,
                y: resolvedSelf.y,
                placeLabel: MapDataLoader.formatPlaceLabel(findPlace: selfInput.findPlace),
                activeIds: [selfInput.id],
                earlierIds: [],
                hasPlacedByHand: resolvedSelf.origin == .villageOrParish,
                allPlacedByHand: resolvedSelf.origin == .villageOrParish,
                hasPlacedBySite: resolvedSelf.origin == .townOrSite,
                allPlacedBySite: resolvedSelf.origin == .townOrSite
            )
            let otherSpots = MapClustering.groupIntoSpots(
                activeInscriptions: [],
                earlierInscriptions: others,
                pointsById: ptsByID
            )
            let nearbyList = MapNearby.findNearby(
                selfId: targetID,
                selfPoint: resolvedSelf,
                candidates: others,
                pointsById: ptsByID,
                limit: 4
            )
            return (otherSpots + [selfSpot], nearbyList)
        }.value
        guard !Task.isCancelled else { return }

        selfPoint = resolvedSelf
        spots = computed.spots
        nearby = computed.nearby
        fitBounds = MapBounds(
            minX: resolvedSelf.x - 160,
            minY: resolvedSelf.y - 120,
            maxX: resolvedSelf.x + 160,
            maxY: resolvedSelf.y + 120
        )
        loaded = true
    }
}
#endif
