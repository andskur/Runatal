import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI
#if !os(watchOS)
import WurdaMapUI
#endif

public struct InscriptionsView: View {
    @Environment(RunatalStore.self) private var store
    public let useSplitLayout: Bool
    public let initialRuneFilterId: String?

    @State private var localMapState: RunatalInscriptionsMapState?
    @State private var showRunePickerSheet = false
    @State private var showFiltersSheet = false
    @State private var filterDraft = InscriptionsFilterState()
    @State private var appliedDebugArgs = false
    @FocusState private var isSearchFocused: Bool

    public init(useSplitLayout: Bool, initialRuneFilterId: String? = nil) {
        self.useSplitLayout = useSplitLayout
        self.initialRuneFilterId = initialRuneFilterId
        if initialRuneFilterId != nil {
            let state = RunatalInscriptionsMapState(persistsViewMode: false, initialViewMode: .list)
            state.runeFilterId = initialRuneFilterId
            self._localMapState = State(initialValue: state)
        } else {
            self._localMapState = State(initialValue: nil)
        }
    }

    private var usesLocalFilters: Bool {
        initialRuneFilterId != nil
    }

    private var activeState: RunatalInscriptionsMapState {
        localMapState ?? store.mapState
    }

    private var runeFilterId: String? {
        activeState.runeFilterId
    }

    private func setRuneFilterId(_ id: String?) {
        let ids: Set<String>?
        if let id, let block = store.runeBlock(for: id), let ch = block.char, !ch.isEmpty {
            ids = Set(store.runeInscriptionIndex.inscriptionIDs(scriptId: block.scriptId, runeChar: ch))
        } else {
            ids = nil
        }
        activeState.setRuneFilter(id: id, inscriptionIDs: ids)
    }

    private var activeRuneBlock: RuneBlock? {
        guard let id = runeFilterId else { return nil }
        return store.runeBlock(for: id)
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { activeState.query },
            set: { newVal in
                activeState.query = newVal
            }
        )
    }

    private var viewModeBinding: Binding<RunatalInscriptionsViewMode> {
        Binding(
            get: { activeState.viewMode },
            set: { newMode in
                activeState.viewMode = newMode
                if newMode == .map {
                    activeState.showingDetailOverMap = false
                    Task {
                        _ = await store.ensureMapFacetsLoaded()
                        _ = await store.ensureMapGeometryAndPointsLoaded()
                        syncLocalStateIfNeeded()
                    }
                }
            }
        )
    }

    private var splitRootRoute: AppRoute? {
        store.inscriptionsPath.first ?? store.defaultSplitRoot(for: .inscriptions)
    }

    private var splitTailBinding: Binding<[AppRoute]> {
        Binding(
            get: { Array(store.inscriptionsPath.dropFirst()) },
            set: { newTail in
                if let root = splitRootRoute {
                    store.setPath([root] + newTail, for: .inscriptions)
                } else {
                    store.setPath(newTail, for: .inscriptions)
                }
            }
        )
    }

    public var body: some View {
        Group {
            if useSplitLayout {
                HStack(spacing: 0) {
                    listColumn(isCompactMapMode: false)
                        .frame(minWidth: 320, idealWidth: 390, maxWidth: 450)
                    Divider()
                    if activeState.viewMode == .map && !activeState.showingDetailOverMap {
                        RunatalInscriptionsMapPane(
                            mapState: activeState,
                            geometry: store.mapGeometryAndPoints?.geometry,
                            mapLoadFailed: store.mapGeometryLoadFailed,
                            showBottomSheet: false,
                            onSelectInscription: { item in
                                store.selectSplitRoot(.inscription(id: item.id), for: .inscriptions)
                                activeState.showingDetailOverMap = true
                            },
                            rowContent: { item in
                                inscriptionRow(item, isSelected: store.selectedInscriptionId == item.id)
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        NavigationStack(path: splitTailBinding) {
                            VStack(spacing: 0) {
                                if activeState.viewMode == .map {
                                    HStack {
                                        Button {
                                            activeState.showingDetailOverMap = false
                                        } label: {
                                            Label("Back to the map", systemImage: "map")
                                                .font(WurdaTypography.small.weight(.semibold))
                                                .foregroundStyle(WurdaColor.accent)
                                        }
                                        .buttonStyle(.plain)
                                        .frame(minHeight: WurdaLayout.minTouchTarget)
                                        .accessibilityIdentifier("map-back-to-map")
                                        Spacer()
                                    }
                                    .padding(.horizontal, WurdaSpace.s4)
                                    .background(WurdaColor.bgPage)
                                    Divider()
                                }
                                Group {
                                    if let root = splitRootRoute {
                                        RunatalRouteDestinationView(
                                            route: root,
                                            sideBySidePoems: true,
                                            showInlineInscriptionTitle: true
                                        )
                                    } else {
                                        ContentUnavailableView("Select an inscription", systemImage: "rectangle.portrait")
                                    }
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                            .runatalRouteDestinations(
                                sideBySidePoems: true,
                                showInlineInscriptionTitle: true
                            )
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(WurdaColor.bgPage)
                #if !os(macOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            } else {
                listColumn(isCompactMapMode: activeState.viewMode == .map)
                    .navigationTitle("Inscriptions")
                    #if !os(macOS)
                    .navigationBarTitleDisplayMode(.inline)
                    #endif
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            RunatalInscriptionsViewModeSwitch(selection: viewModeBinding)
                        }
                    }
                    .background(WurdaColor.bgPage)
            }
        }
        .task {
            await store.ensureInscriptionsLoaded()
            #if DEBUG
            if !appliedDebugArgs && !usesLocalFilters {
                appliedDebugArgs = true
                if let q = store.debugInscriptionsQuery { activeState.query = q }
                if store.debugInscriptionsPhotoOnly == true && !activeState.isWithPhotoOn { activeState.toggleWithPhoto() }
                if let a = store.debugInscriptionsAge { activeState.selectAge(a) }
            }
            #endif
            syncLocalStateIfNeeded()
            if activeState.viewMode == .map {
                _ = await store.ensureMapFacetsLoaded()
                _ = await store.ensureMapGeometryAndPointsLoaded()
                syncLocalStateIfNeeded()
            }
        }
        .onChange(of: store.allInscriptions.count) { _, _ in
            syncLocalStateIfNeeded()
        }
        .onChange(of: store.placeholderEnrichmentVersion) { _, _ in
            if let local = localMapState {
                local.refreshItemsOnly(store.allInscriptions)
            }
        }
        .onChange(of: store.runeIndexVersion) { _, _ in
            syncLocalStateIfNeeded()
        }
        .onChange(of: store.mapFacets?.entries.count) { _, _ in
            syncLocalStateIfNeeded()
        }
        .onChange(of: store.mapGeometryAndPoints?.points.version) { _, _ in
            syncLocalStateIfNeeded()
        }
        .sheet(isPresented: $showRunePickerSheet) {
            RuneFilterPickerSheet(selectedLetterId: runeFilterId) { chosen in
                setRuneFilterId(chosen)
                showRunePickerSheet = false
            }
        }
        .sheet(isPresented: sheetFiltersBinding) {
            NavigationStack {
                WurdaMapFilterView(
                    filters: $filterDraft,
                    prepared: activeState.preparedInscriptions,
                    counts: draftFacetCounts,
                    resultCount: draftResultCount,
                    hidePhotoInMore: true,
                    showApplyButton: true,
                    onApply: {
                        activeState.applyPanelFilters(filterDraft)
                        showFiltersSheet = false
                    }
                )
            }
            #if os(iOS)
            .presentationDetents([.large])
            #endif
        }
    }

    private var sheetFiltersBinding: Binding<Bool> {
        Binding(
            get: { !useSplitLayout && showFiltersSheet },
            set: { showFiltersSheet = $0 }
        )
    }

    private var popoverFiltersBinding: Binding<Bool> {
        Binding(
            get: { useSplitLayout && showFiltersSheet },
            set: { showFiltersSheet = $0 }
        )
    }

    private var draftFacetCounts: InscriptionsFacetCounts {
        guard !activeState.preparedInscriptions.isEmpty else { return activeState.facetCounts }
        var eval = filterDraft
        eval.age = .all
        eval.query = BindruneHelper.stripZWJ(activeState.query)
        eval.word = activeState.runeFilterId
        let runeIds: Set<String>? = {
            guard let id = activeState.runeFilterId,
                  let blk = store.runeBlock(for: id),
                  let ch = blk.char, !ch.isEmpty else { return nil }
            return Set(store.runeInscriptionIndex.inscriptionIDs(scriptId: blk.scriptId, runeChar: ch))
        }()
        let agePred: ((MapInscriptionInput) -> Bool)? = (activeState.runeFilterId == nil && activeState.selectedAge != .all) ? { input in
            InscriptionAgeFilter.age(forCorpus: input.corpus) == activeState.selectedAge
        } : nil
        return InscriptionsFilterEngine.evaluate(
            prepared: activeState.preparedInscriptions,
            state: eval,
            wordIds: runeIds,
            agePredicate: agePred
        ).counts
    }

    private var draftResultCount: Int {
        guard !activeState.preparedInscriptions.isEmpty else { return activeState.filteredInscriptions.count }
        var eval = filterDraft
        eval.age = .all
        eval.query = BindruneHelper.stripZWJ(activeState.query)
        eval.word = activeState.runeFilterId
        let runeIds: Set<String>? = {
            guard let id = activeState.runeFilterId,
                  let blk = store.runeBlock(for: id),
                  let ch = blk.char, !ch.isEmpty else { return nil }
            return Set(store.runeInscriptionIndex.inscriptionIDs(scriptId: blk.scriptId, runeChar: ch))
        }()
        let agePred: ((MapInscriptionInput) -> Bool)? = (activeState.runeFilterId == nil && activeState.selectedAge != .all) ? { input in
            InscriptionAgeFilter.age(forCorpus: input.corpus) == activeState.selectedAge
        } : nil
        return InscriptionsFilterEngine.evaluate(
            prepared: activeState.preparedInscriptions,
            state: eval,
            wordIds: runeIds,
            agePredicate: agePred
        ).filtered.count
    }

    private func syncLocalStateIfNeeded() {
        guard let local = localMapState else { return }
        let runeIds: Set<String>? = {
            guard let id = local.runeFilterId,
                  let blk = store.runeBlock(for: id),
                  let ch = blk.char, !ch.isEmpty else { return nil }
            return Set(store.runeInscriptionIndex.inscriptionIDs(scriptId: blk.scriptId, runeChar: ch))
        }()
        local.configure(
            inscriptions: store.allInscriptions,
            facets: store.mapFacets,
            photoIDs: Set(store.photoStore.firstLocalPhotoURLByID.keys),
            points: store.mapGeometryAndPoints?.points,
            runeFilterId: local.runeFilterId,
            runeInscriptionIDs: runeIds
        )
    }

    private func openFilters() {
        filterDraft = activeState.filterState
        showFiltersSheet = true
        Task {
            _ = await store.ensureMapFacetsLoaded()
            syncLocalStateIfNeeded()
        }
    }

    private func listColumn(isCompactMapMode: Bool) -> some View {
        let shownRows: [IndexedInscription] = {
            if useSplitLayout && activeState.viewMode == .map {
                return activeState.mapListInscriptions
            }
            return activeState.listInscriptions
        }()

        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                if useSplitLayout {
                    HStack(alignment: .center, spacing: WurdaSpace.s2) {
                        Text("Inscriptions")
                            .font(WurdaTypography.heading)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: WurdaSpace.s2)
                        RunatalInscriptionsViewModeSwitch(selection: viewModeBinding)
                    }
                }

                SearchField(
                    text: queryBinding,
                    prompt: "Search by place, number or text",
                    onSubmit: { isSearchFocused = false }
                )
                .focused($isSearchFocused)
                .submitLabel(.search)
                .onChange(of: activeState.query) { _, newVal in
                    // Custom keyboards insert "\n" on Return; dismiss search keyboard cleanly.
                    if newVal.contains("\n") {
                        queryBinding.wrappedValue = newVal.replacingOccurrences(of: "\n", with: "")
                        isSearchFocused = false
                    }
                }

                if activeRuneBlock == nil {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: WurdaSpace.s2) {
                            ForEach(InscriptionAgeFilter.allCases) { age in
                                ageChip(age)
                            }
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: WurdaSpace.s2) {
                        filtersChip
                        if let runeBlock = activeRuneBlock {
                            activeRuneChip(runeBlock)
                        } else {
                            Button {
                                showRunePickerSheet = true
                            } label: {
                                Text("Rune")
                                    .font(WurdaTypography.small.weight(.semibold))
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .padding(.horizontal, WurdaSpace.s3)
                                    .frame(minHeight: 34)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(WurdaColor.bgCard)
                                    )
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(WurdaColor.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        withPhotoChip
                    }
                }

                if !isCompactMapMode {
                    HStack(spacing: WurdaSpace.s2) {
                        Text(countText(shownCount: shownRows.count))
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .lineLimit(1)
                        Spacer()
                        if useSplitLayout && activeState.viewMode == .map && activeState.selectedSpot != nil {
                            Button("Clear place") {
                                activeState.clearSelectedSpot()
                            }
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(WurdaColor.accent)
                            .buttonStyle(.plain)
                        }
                    }
                }

                if activeState.showUnmappedOnly && !isCompactMapMode {
                    HStack(spacing: WurdaSpace.s2) {
                        Text("Showing finds without an exact spot")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Spacer()
                        Button("Show all") {
                            activeState.showAllFromUnmapped()
                        }
                        .font(WurdaTypography.small.weight(.semibold))
                        .foregroundStyle(WurdaColor.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }

                if store.mapFacetsLoadFailed {
                    Text("Filter details could not be loaded. Showing basic groups.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .padding(.vertical, 2)
                }

                if let notice = activeState.clearedFiltersNotice {
                    HStack(spacing: WurdaSpace.s2) {
                        Text(notice)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                        Spacer()
                        Button("Dismiss") {
                            activeState.clearedFiltersNotice = nil
                        }
                        .font(WurdaTypography.small.weight(.semibold))
                        .foregroundStyle(WurdaColor.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.top, WurdaSpace.s2)
            .padding(.bottom, WurdaSpace.s2)
            .background(WurdaColor.bgPage)

            if store.inscriptionsLoading && store.allInscriptions.isEmpty {
                VStack(spacing: WurdaSpace.s3) {
                    ProgressView()
                    Text("Loading inscriptions")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = store.inscriptionsError, store.allInscriptions.isEmpty {
                VStack(spacing: WurdaSpace.s3) {
                    Text(error)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") {
                        store.retryInscriptionsLoad()
                    }
                    .buttonStyle(WurdaPrimaryButtonStyle())
                }
                .padding(WurdaSpace.s4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isCompactMapMode {
                RunatalInscriptionsMapPane(
                    mapState: activeState,
                    geometry: store.mapGeometryAndPoints?.geometry,
                    mapLoadFailed: store.mapGeometryLoadFailed,
                    showBottomSheet: true,
                    onSelectInscription: { item in
                        store.push(.inscription(id: item.id), isSplitLayout: false)
                    },
                    rowContent: { item in
                        inscriptionRow(item, isSelected: false)
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if shownRows.isEmpty {
                VStack(spacing: WurdaSpace.s3) {
                    Text(WurdaMapCopy.noInscriptionsMatch)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                    if activeState.hasAnyFilter || activeState.showUnmappedOnly {
                        Button("Clear all") {
                            activeState.clearAllFiltersAndSearch()
                        }
                        .buttonStyle(WurdaPrimaryButtonStyle())
                        .accessibilityIdentifier("inscriptions-empty-clear-all")
                    }
                }
                .padding(WurdaSpace.s5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(shownRows) { item in
                            if useSplitLayout {
                                let isSelected = store.selectedInscriptionId == item.id
                                Button {
                                    store.selectSplitRoot(.inscription(id: item.id), for: .inscriptions)
                                    if activeState.viewMode == .map {
                                        activeState.showingDetailOverMap = true
                                    }
                                } label: {
                                    inscriptionRow(item, isSelected: isSelected)
                                }
                                .buttonStyle(.plain)
                                .onHover { hovering in
                                    guard activeState.viewMode == .map else { return }
                                    activeState.highlightedSpotKey = hovering
                                        ? activeState.spotKey(forInscriptionID: item.id)
                                        : nil
                                }
                            } else {
                                NavigationLink(value: AppRoute.inscription(id: item.id)) {
                                    inscriptionRow(item, isSelected: false)
                                }
                                .buttonStyle(.plain)
                            }
                            Divider()
                                .overlay(WurdaColor.border.opacity(0.6))
                                .padding(.leading, WurdaSpace.s4 + 60 + WurdaSpace.s3)
                        }

                        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                            Text("Where the source names no form, runes are shown in long-branch.")
                            Text("Based on Samnordisk runtextdatabas (Rundata, ODbL) and RuneS-Datenbank (CC BY-SA 4.0).")
                        }
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, WurdaSpace.s4)
                        .padding(.vertical, WurdaSpace.s4)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(
            WurdaColor.bgPage
                .contentShape(Rectangle())
                .onTapGesture { isSearchFocused = false }
        )
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isSearchFocused = false }
            }
        }
        #endif
    }

    private func countText(shownCount: Int) -> String {
        let total = store.allInscriptions.count
        if total == 0 {
            return ""
        }
        if useSplitLayout && activeState.viewMode == .map {
            if let spot = activeState.selectedSpot {
                let name = MapClustering.spotDisplayName(spot: spot, inscriptionsById: activeState.inputsByID)
                return "\(name) · \(WurdaMapCopy.findsHere(spot.activeIds.count))"
            }
            return WurdaMapCopy.findsInView(shownCount)
        }
        if runeFilterId != nil {
            return "\(InscriptionsFormatting.formatCount(shownCount)) \(shownCount == 1 ? "inscription" : "inscriptions")"
        }
        if activeState.hasAnyFilter || activeState.showUnmappedOnly {
            return "\(InscriptionsFormatting.formatCount(shownCount)) of \(InscriptionsFormatting.formatCount(total))"
        }
        return "\(InscriptionsFormatting.formatCount(total)) inscriptions"
    }

    private var filtersChip: some View {
        let badge = activeState.activePanelFacetCount
        let isActive = badge > 0
        return Button {
            openFilters()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.caption.weight(.semibold))
                Text("Filters")
                    .font(WurdaTypography.small.weight(.semibold))
                if badge > 0 {
                    Text("\(badge)")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(WurdaColor.bgCard.opacity(0.24)))
                }
            }
            .foregroundStyle(isActive ? WurdaColor.bgCard : WurdaColor.textPrimary)
            .padding(.horizontal, WurdaSpace.s3)
            .frame(minHeight: 34)
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? WurdaColor.textPrimary : WurdaColor.bgCard)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isActive ? WurdaColor.textPrimary : WurdaColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inscriptions-filters-button")
        .popover(isPresented: popoverFiltersBinding, arrowEdge: .bottom) {
            WurdaMapFilterView(
                filters: Binding(
                    get: { activeState.filterState },
                    set: { activeState.applyPanelFilters($0) }
                ),
                prepared: activeState.preparedInscriptions,
                counts: activeState.facetCounts,
                resultCount: activeState.filteredInscriptions.count,
                hidePhotoInMore: true,
                showApplyButton: false
            )
            .frame(width: 380, height: 520)
        }
    }

    private func activeRuneChip(_ block: RuneBlock) -> some View {
        let isSL = StavelessFont.isStavelessScript(block.scriptId)
        let glyph = isSL ? StavelessFont.displayText(block.char ?? "") : (block.char ?? "")
        let label = "\(RunatalStore.scriptDisplayLabel(for: block.scriptId))"
        return Button {
            setRuneFilterId(nil)
        } label: {
            HStack(spacing: 6) {
                Text(glyph)
                    .runatalRunicFont(scriptId: block.scriptId, baseSize: 15, relativeTo: .subheadline)
                Text(label)
                    .font(WurdaTypography.small.weight(.semibold))
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(WurdaColor.bgCard)
            .padding(.horizontal, WurdaSpace.s3)
            .frame(minHeight: 34)
            .background(
                Capsule(style: .continuous)
                    .fill(WurdaColor.textPrimary)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove rune filter \(RunatalStore.primaryName(for: block)) \(label)")
    }

    private var withPhotoChip: some View {
        let active = activeState.isWithPhotoOn
        return Button {
            activeState.toggleWithPhoto()
        } label: {
            Text("With photo")
                .font(WurdaTypography.small.weight(.semibold))
                .foregroundStyle(active ? WurdaColor.bgCard : WurdaColor.textPrimary)
                .padding(.horizontal, WurdaSpace.s3)
                .frame(minHeight: 34)
                .background(
                    Capsule(style: .continuous)
                        .fill(active ? WurdaColor.textPrimary : WurdaColor.bgCard)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(active ? WurdaColor.textPrimary : WurdaColor.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func ageChip(_ age: InscriptionAgeFilter) -> some View {
        let isSelected = activeState.selectedAge == age
        return Button {
            activeState.selectAge(age)
        } label: {
            Text(age.title)
                .font(WurdaTypography.small.weight(.semibold))
                .foregroundStyle(isSelected ? WurdaColor.bgCard : WurdaColor.textPrimary)
                .padding(.horizontal, WurdaSpace.s3)
                .frame(minHeight: 34)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? WurdaColor.textPrimary : WurdaColor.bgCard)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(isSelected ? WurdaColor.textPrimary : WurdaColor.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func inscriptionRow(_ item: IndexedInscription, isSelected: Bool) -> some View {
        HStack(alignment: .center, spacing: WurdaSpace.s3) {
            #if !os(watchOS)
            InscriptionRowThumbnailView(
                fileURL: item.thumbnailURL,
                placeholderKind: item.placeholderKind,
                size: 60
            )
            #endif

            VStack(alignment: .leading, spacing: 2) {
                Text(item.signum)
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .lineLimit(1)

                if !item.metadataLine.isEmpty {
                    Text(item.metadataLine)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .lineLimit(2)
                }

                if let runeBlock = activeRuneBlock,
                   let target = runeBlock.char, !target.isEmpty,
                   let runes = item.runesText, !runes.isEmpty {
                    let attr = RuneSnippetFormatter.highlightedSnippet(
                        runes: runes,
                        targetChar: target,
                        isStaveless: item.isStaveless
                    )
                    Text(attr)
                        .runatalRunicFont(
                            scriptId: item.isStaveless ? "younger-futhark.staveless" : runeBlock.scriptId,
                            baseSize: 17,
                            relativeTo: .body
                        )
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                } else if let runes = item.runesText, !runes.isEmpty {
                    let glyph = item.isStaveless
                        ? StavelessFont.displayText(runes)
                        : runes
                    Text(glyph)
                        .runatalRunicFont(
                            scriptId: item.isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                            baseSize: 17,
                            relativeTo: .body
                        )
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                } else {
                    if !item.cleanTransliteration.isEmpty {
                        Text(item.cleanTransliteration)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .lineLimit(1)
                    }
                    if let reason = item.noRunesReason, !reason.isEmpty {
                        Text(reason)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, WurdaSpace.s4)
        .padding(.vertical, WurdaSpace.s3)
        .background(isSelected ? WurdaColor.bgSurface : Color.clear)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(rowAccessibilityLabel(for: item))
    }

    private func rowAccessibilityLabel(for item: IndexedInscription) -> String {
        var parts = [item.signum]
        if !item.metadataLine.isEmpty {
            parts.append(item.metadataLine)
        }
        if item.hasPhoto {
            parts.append("has a photo")
        }
        return parts.joined(separator: ", ")
    }
}

public struct InscriptionDetailView: View {
    @Environment(RunatalStore.self) private var store
    public let inscriptionId: String
    public let showInlineTitle: Bool

    @State private var inscription: InscriptionResult?
    @State private var photoContent: InscriptionPhotoContent = .none
    @State private var photoLoaded = false
    @State private var loadGate = ScreenLoadGate<String>()
    @State private var loadError: String?

    public init(inscriptionId: String, showInlineTitle: Bool = false) {
        self.inscriptionId = inscriptionId
        self.showInlineTitle = showInlineTitle
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    if let ins = inscription {
                        detailBody(ins, availableWidth: max(proxy.size.width - (WurdaSpace.s4 * 2), 240))
                    } else if let loadError {
                        Text(loadError)
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                    } else {
                        ProgressView("Loading inscription")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, WurdaSpace.s6)
                    }
                }
                .padding(WurdaSpace.s4)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(WurdaColor.bgPage)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle(inscription?.signum ?? "")
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .task(id: inscriptionId) {
            await load()
        }
    }

    @ViewBuilder
    private func detailBody(_ ins: InscriptionResult, availableWidth: CGFloat) -> some View {
        if showInlineTitle {
            Text(ins.signum)
                .font(WurdaTypography.title)
                .foregroundStyle(WurdaColor.textPrimary)
                #if !os(watchOS)
                .textSelection(.enabled)
                #endif
                .accessibilityAddTraits(.isHeader)
        }

        if let featuredTitle = InscriptionsFormatting.featuredTitles[ins.id] {
            Text(featuredTitle)
                .font(WurdaTypography.heading)
                .foregroundStyle(WurdaColor.textSecondary)
        }

        let metadata = InscriptionsFormatting.displayMetadataLine(
            signum: ins.signum,
            objectTypeEn: ins.object.objectTypeEn,
            findPlace: ins.object.findPlace,
            datingText: ins.dating.text,
            lost: ins.object.lost
        )
        if !metadata.isEmpty {
            Text(metadata)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
                #if !os(watchOS)
                .textSelection(.enabled)
                #endif
        }

        // Photo (or quiet default drawing) first
        #if !os(watchOS)
        let placeholderKind = InscriptionPlaceholderKind.classify(
            objectTypeEn: ins.object.objectTypeEn,
            materialEn: ins.object.materialEn,
            materialTypeEn: ins.object.materialTypeEn
        )
        switch photoContent {
        case .photos(let items) where !items.isEmpty:
            InscriptionHeroPhotoView(
                signum: ins.signum,
                photos: items,
                maxImageHeight: 360,
                availableWidth: availableWidth
            )
        case .linkOnly(let link):
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                InscriptionPlaceholderBannerView(kind: placeholderKind, height: 150)
                Text(InscriptionHeroPhotoView.underlinedLinks(InscriptionPhotoCaptionBuilder.linkNotice(for: link)))
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .tint(WurdaColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        case .none where photoLoaded:
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                InscriptionPlaceholderBannerView(kind: placeholderKind, height: 150)
                Text("We have no open photo of this find.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        default:
            EmptyView()
        }
        #endif

        // Dark rune hero panel (always shows engine runes or transliteration + reason)
        runeHeroPanel(ins)

        // English translation card right under runes (matching inscription.png)
        if let english = ins.readings.first(where: { $0.kind == "english" || $0.kind == "translation_en" }) {
            let isNorwegian = english.text.trimmingCharacters(in: .whitespaces).hasPrefix("[Norska]")
            let rawText = isNorwegian
                ? english.text.replacingOccurrences(of: "[Norska]", with: "").trimmingCharacters(in: .whitespaces)
                : english.text
            let bodyText = InscriptionsFormatting.cleanSideMarkers(rawText)
            SectionCard(title: isNorwegian ? "Norwegian (Rundata)" : "Translation") {
                RuneAwareText.bodyText(bodyText)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if !os(watchOS)
                    .textSelection(.enabled)
                    #endif
            }
        }

        #if !os(watchOS)
        RunatalWhereFoundMapCardView(inscription: ins) { nearbyID in
            store.openInscription(id: nearbyID)
        }
        #endif

        // N A104 kennings linking to each rune
        if ins.id == "n-a104", !store.na104Kennings.isEmpty {
            na104KenningsCard
        }

        // Elder Futhark rune row lesson on G 88 (Kylver) and Ög 178 (Vadstena)
        if ins.id == "g-88" || ins.id == "og-178" {
            elderFutharkRowCard(for: ins)
        }

        // Readings & transliteration
        readingsCard(ins)

        // Icelandic poem parallels on N A104
        if ins.id == "n-a104", !store.icelandicParallels.isEmpty {
            icelandicParallelsCard
        }

        // Object / place / date details
        detailsCard(ins)

        // Source attribution
        sourcesCard(ins)
    }

    private func runeHeroPanel(_ ins: InscriptionResult) -> some View {
        let cleanTranslit = InscriptionsFormatting.cleanRundataText(ins.transliteration)
        let trimmedRunes = ins.runes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasRunes = (trimmedRunes?.isEmpty == false)
        let trimmedNote = ins.runesNote?.trimmingCharacters(in: .whitespacesAndNewlines)
        let isStaveless = ins.runeVariant?.contains(where: { $0.contains("staveless") }) == true
        let shownText: String = {
            if hasRunes, let runes = trimmedRunes {
                return isStaveless ? StavelessFont.displayText(runes) : runes
            }
            return cleanTranslit
        }()

        return VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                if !shownText.isEmpty {
                    if hasRunes {
                        #if !os(watchOS)
                        if !isStaveless,
                           BindruneHelper.hasBindrune(shownText),
                           let bindruneScript = BindruneHelper.scriptIdForBindrunes(
                               corpus: ins.corpus ?? "",
                               runeVariant: ins.runeVariant
                           ) {
                            BindruneRuneTextView(
                                runes: shownText,
                                combinations: store.bindrunes(for: bindruneScript),
                                baseSize: 26,
                                relativeTo: .title2
                            )
                        } else {
                            Text(shownText)
                                .runatalRunicFont(
                                    scriptId: isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                                    baseSize: 26,
                                    relativeTo: .title2
                                )
                                .foregroundStyle(WurdaColor.runePanelFg)
                                .textSelection(.enabled)
                        }
                        #else
                        Text(shownText)
                            .runatalRunicFont(
                                scriptId: isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                                baseSize: 26,
                                relativeTo: .title2
                            )
                            .foregroundStyle(WurdaColor.runePanelFg)
                        #endif
                    } else {
                        Text(shownText)
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.runePanelFg)
                            #if !os(watchOS)
                            .textSelection(.enabled)
                            #endif
                    }
                }

                if !hasRunes {
                    Text(InscriptionsFormatting.formatNoRunesReason(ins.runesReason))
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                        .fixedSize(horizontal: false, vertical: true)
                        #if !os(watchOS)
                        .textSelection(.enabled)
                        #endif
                }

                if let proposed = InscriptionsFormatting.proposedReadings[ins.id] {
                    Text("Proposed reading: \(proposed)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                }
            }
            .padding(WurdaSpace.s5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                    .fill(WurdaColor.runePanelBg)
            )

            if let note = trimmedNote, !note.isEmpty {
                RuneAwareText.smallText(note)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if !os(watchOS)
                    .textSelection(.enabled)
                    #endif
            }
        }
    }

    private func readingsCard(_ ins: InscriptionResult) -> some View {
        let extraReadings = ins.readings.filter {
            $0.kind != "english" && $0.kind != "translation_en"
        }
        return SectionCard(title: "Text") {
            ForEach(Array(extraReadings.enumerated()), id: \.offset) { idx, reading in
                if idx > 0 {
                    Divider()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(InscriptionsFormatting.formatReadingLabel(reading.kind, text: reading.text))
                        .font(WurdaTypography.label)
                        .foregroundStyle(WurdaColor.textMuted)
                    Text(InscriptionsFormatting.cleanSideMarkers(reading.text))
                        .font(reading.kind == "fvn" || reading.kind == "fornspr" ? WurdaTypography.lemmaForm : WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        #if !os(watchOS)
                        .textSelection(.enabled)
                        #endif
                }
            }

            if !extraReadings.isEmpty {
                Divider()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Transliteration")
                    .font(WurdaTypography.label)
                    .foregroundStyle(WurdaColor.textMuted)
                Text(ins.transliteration)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if !os(watchOS)
                    .textSelection(.enabled)
                    #endif
            }
        }
    }

    private var na104KenningsCard: some View {
        SectionCard(title: "Kennings") {
            ForEach(Array(store.na104Kennings.enumerated()), id: \.element.id) { idx, entry in
                if idx > 0 {
                    Divider()
                }
                Button {
                    store.openRune(letterId: entry.targetLetterId)
                } label: {
                    HStack(spacing: WurdaSpace.s3) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.kenning.normalised)
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)
                            if let lit = entry.kenning.translations["en"]?.literal {
                                Text(lit)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(entry.runeName)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textPrimary)
                            if let hint = entry.meaningHint {
                                Text(hint)
                                    .font(WurdaTypography.label)
                                    .foregroundStyle(WurdaColor.textMuted)
                                    .lineLimit(1)
                            }
                        }
                        Text(entry.runeChar)
                            .wurdaRunicFont(baseSize: 22, relativeTo: .title3)
                            .foregroundStyle(WurdaColor.textPrimary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var icelandicParallelsCard: some View {
        SectionCard(title: "Parallels") {
            ForEach(Array(store.icelandicParallels.enumerated()), id: \.offset) { idx, item in
                if idx > 0 {
                    Divider()
                }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.kenning.normalised)
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        if let lit = item.kenning.translations["en"]?.literal {
                            Text(lit)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                        Text(item.runeName)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    Spacer()
                    Text("Icelandic poem")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
            Button("Open the Icelandic poem") {
                store.openPoem(id: "icelandic")
            }
            .font(WurdaTypography.label)
            .foregroundStyle(WurdaColor.accent)
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }

    private func elderFutharkRowCard(for ins: InscriptionResult) -> some View {
        let letters = store.letters(for: "elder-futhark")
        let aettRanges: [(String, Range<Int>)] = [
            ("First ætt", 0..<min(8, letters.count)),
            ("Second ætt", min(8, letters.count)..<min(16, letters.count)),
            ("Third ætt", min(16, letters.count)..<letters.count),
        ]
        return SectionCard(title: "Rune row") {
            Text(ins.id == "g-88"
                 ? "The Kylver stone preserves one of the earliest complete 24-rune Elder Futhark rows."
                 : "The Vadstena bracteate groups the 24-rune Elder Futhark into three sets of eight (ættir).")
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)

            ForEach(aettRanges, id: \.0) { title, range in
                if !range.isEmpty {
                    VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                        Text(title)
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.textMuted)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: WurdaSpace.s1), count: 8), spacing: WurdaSpace.s1) {
                            ForEach(letters[range], id: \.id) { letter in
                                Button {
                                    store.openRune(letterId: letter.id)
                                } label: {
                                    VStack(spacing: 1) {
                                        Text(letter.char ?? "")
                                            .wurdaRunicFont(baseSize: 20, relativeTo: .title3)
                                            .foregroundStyle(WurdaColor.textPrimary)
                                        Text(letter.translit)
                                            .font(WurdaTypography.label)
                                            .foregroundStyle(WurdaColor.textMuted)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(WurdaColor.bgSurface)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(RunatalStore.spokenName(for: letter))
                            }
                        }
                    }
                }
            }
        }
    }

    private func detailsCard(_ ins: InscriptionResult) -> some View {
        let placeParts = InscriptionsFormatting.formatDetailFindPlace(signum: ins.signum, findPlace: ins.object.findPlace)
        let dating = InscriptionsFormatting.formatDatingEn(ins.dating.text)
        let material = ins.object.materialEn ?? ins.object.materialTypeEn
        let objectName: String? = {
            if let obj = ins.object.objectTypeEn, !obj.isEmpty {
                return ins.object.lost ? "\(InscriptionsFormatting.capitalizedFirst(obj)), now lost" : InscriptionsFormatting.capitalizedFirst(obj)
            }
            return ins.object.lost ? "Now lost" : nil
        }()
        let rows: [(String, String)] = [
            ("Object", objectName),
            ("Material", material.map { InscriptionsFormatting.capitalizedFirst($0) }),
            ("Place", placeParts.isEmpty ? (ins.object.findPlace.unknownProvenance == true ? "Unknown find place" : nil) : placeParts.joined(separator: ", ")),
            ("Date", dating.isEmpty ? nil : dating),
            ("Location", ins.object.currentLocation),
            ("Collection", ins.corpusLabel),
            ("Other signa", ins.otherSigna.isEmpty ? nil : ins.otherSigna.joined(separator: ", ")),
        ].compactMap { label, value in
            guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
            return (label, v)
        }

        return Group {
            if !rows.isEmpty {
                SectionCard(title: "Details") {
                    ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                        if idx > 0 {
                            Divider()
                        }
                        HStack(alignment: .firstTextBaseline, spacing: WurdaSpace.s3) {
                            Text(row.0)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textMuted)
                                .frame(width: 84, alignment: .leading)
                            Text(row.1)
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                #if !os(watchOS)
                                .textSelection(.enabled)
                                #endif
                        }
                    }
                }
            }
        }
    }

    private func sourcesCard(_ ins: InscriptionResult) -> some View {
        let sourceURLString = ins.sourceUrl ?? ins.source.url
        let sourceURL = URL(string: sourceURLString).flatMap {
            InscriptionPhotoResolver.isSafeHTTPS($0) ? $0 : nil
        }
        return SectionCard(title: "Sources") {
            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                Text("\(ins.source.database.isEmpty ? "Rundata" : ins.source.database) (\(ins.signum))")
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.textPrimary)
                if !ins.source.licence.isEmpty {
                    Text(ins.source.licence)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                Text("Based on the Scandinavian Runic-text Database, Uppsala University (ODbL), and RuneS-Datenbank (CC BY-SA 4.0).")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
                if let sourceURL {
                    Link("Open record at source", destination: sourceURL)
                        .font(WurdaTypography.small.weight(.semibold))
                        .foregroundStyle(WurdaColor.accent)
                        .padding(.top, 2)
                }
            }
        }
    }

    private func load() async {
        guard loadGate.shouldLoad(for: inscriptionId) else {
            return
        }
        loadError = nil
        if loadGate.shouldClearExistingContent(for: inscriptionId) {
            inscription = nil
            photoContent = .none
            photoLoaded = false
        }
        do {
            let loaded = try await store.loadInscriptionDetail(inscriptionId)
            guard !Task.isCancelled else { return }
            inscription = loaded
            // Wait only for the fast photo index (~90-170 ms), not the full 6,690-row list.
            await store.ensurePhotosLoaded()
            guard !Task.isCancelled else { return }
            let resolvedPhotos = await store.photoStore.content(for: loaded.id)
            if !Task.isCancelled {
                photoContent = resolvedPhotos
                photoLoaded = true
                loadGate.markLoaded(for: inscriptionId)
            }
        } catch {
            if !Task.isCancelled {
                loadGate.markFailed(for: inscriptionId)
                loadError = RunatalErrorFormatter.inscriptionDetailMessage(for: error)
            }
        }
    }
}

private struct RuneFilterPickerSheet: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let selectedLetterId: String?
    let onSelect: (String?) -> Void

    @State private var scriptTab: RuneScriptTab = .elder
    @State private var youngerForm: YoungerForm = .longBranch

    private var activeScriptId: String {
        scriptTab == .younger ? youngerForm.scriptId : scriptTab.defaultScriptId
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    Picker("Alphabet", selection: $scriptTab) {
                        ForEach(RuneScriptTab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)

                    if scriptTab == .younger {
                        Picker("Form", selection: $youngerForm) {
                            ForEach(YoungerForm.allCases) { form in
                                Text(form.title).tag(form)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    let letters = store.letters(for: activeScriptId)
                    let cols = Array(repeating: GridItem(.flexible(), spacing: WurdaSpace.s2), count: 4)
                    LazyVGrid(columns: cols, spacing: WurdaSpace.s2) {
                        ForEach(letters, id: \.id) { letter in
                            let glyph = StavelessFont.isStavelessScript(activeScriptId)
                                ? StavelessFont.displayText(letter.char ?? "")
                                : (letter.char ?? "")
                            let cnt = store.runeInscriptionIndex.count(scriptId: activeScriptId, runeChar: letter.char ?? "")
                            let isSelected = selectedLetterId == letter.id
                            Button {
                                onSelect(letter.id)
                            } label: {
                                VStack(spacing: 2) {
                                    Text(glyph)
                                        .runatalRunicFont(scriptId: activeScriptId, baseSize: 24, relativeTo: .title3)
                                        .foregroundStyle(isSelected ? WurdaColor.accent : WurdaColor.textPrimary)
                                    Text(RunatalStore.primaryName(for: letter))
                                        .font(WurdaTypography.label)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                        .lineLimit(1)
                                    Text(InscriptionsFormatting.formatCount(cnt))
                                        .font(.caption2)
                                        .foregroundStyle(WurdaColor.textMuted)
                                }
                                .frame(maxWidth: .infinity, minHeight: 68)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                        .fill(isSelected ? WurdaColor.accent.opacity(0.12) : WurdaColor.bgCard)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                        .stroke(isSelected ? WurdaColor.accent : WurdaColor.border, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(cnt == 0)
                            .opacity(cnt == 0 ? 0.4 : 1.0)
                        }
                    }
                }
                .padding(WurdaSpace.s4)
            }
            .background(WurdaColor.bgPage)
            .navigationTitle("Filter by rune")
            .toolbar {
                if selectedLetterId != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Clear") { onSelect(nil) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 460)
        #endif
    }
}
