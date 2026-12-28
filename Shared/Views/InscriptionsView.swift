import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct InscriptionsView: View {
    @Environment(RunatalStore.self) private var store
    public let useSplitLayout: Bool

    @State private var query = ""
    @State private var selectedAge: InscriptionAgeFilter = .all
    @State private var selectedRegion: InscriptionRegionFilter = .all
    @State private var withPhotoOnly = false
    @State private var filtered: [IndexedInscription] = []
    @State private var appliedDebugArgs = false

    public init(useSplitLayout: Bool) {
        self.useSplitLayout = useSplitLayout
    }

    public var body: some View {
        Group {
            if useSplitLayout {
                HStack(spacing: 0) {
                    listColumn
                        .frame(minWidth: 300, idealWidth: 380, maxWidth: 440)
                    Divider()
                    Group {
                        if let id = store.selectedInscriptionId {
                            InscriptionDetailView(inscriptionId: id, showInlineTitle: true)
                        } else {
                            ContentUnavailableView("Select an inscription", systemImage: "rectangle.portrait")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(WurdaColor.bgPage)
                #if !os(macOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            } else {
                listColumn
                    .navigationTitle("Inscriptions")
                    .background(WurdaColor.bgPage)
                    .navigationDestination(for: String.self) { inscriptionId in
                        InscriptionDetailView(inscriptionId: inscriptionId)
                    }
            }
        }
        .task {
            await store.ensureInscriptionsLoaded()
            #if DEBUG
            if !appliedDebugArgs {
                appliedDebugArgs = true
                if let q = store.debugInscriptionsQuery { query = q }
                if let p = store.debugInscriptionsPhotoOnly { withPhotoOnly = p }
                if let a = store.debugInscriptionsAge { selectedAge = a }
            }
            #endif
            recomputeFilter()
        }
        .onChange(of: store.allInscriptions.count) { _, _ in
            recomputeFilter()
        }
        .task(id: query) {
            if !query.isEmpty {
                try? await Task.sleep(for: .milliseconds(120))
            }
            guard !Task.isCancelled else { return }
            await recomputeFilterAsync()
        }
        .onChange(of: selectedAge) { _, _ in
            recomputeFilter()
        }
        .onChange(of: selectedRegion) { _, _ in
            recomputeFilter()
        }
        .onChange(of: withPhotoOnly) { _, _ in
            recomputeFilter()
        }
    }

    private var listColumn: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: WurdaSpace.s3) {
                SearchField(text: $query, prompt: "Search by place, number or text")
                    .submitLabel(.search)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: WurdaSpace.s2) {
                        ForEach(InscriptionAgeFilter.allCases) { age in
                            ageChip(age)
                        }
                    }
                }

                HStack(spacing: WurdaSpace.s2) {
                    Text(countText)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: WurdaSpace.s2)

                    Button {
                        withPhotoOnly.toggle()
                    } label: {
                        Text("With photo")
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(withPhotoOnly ? WurdaColor.bgCard : WurdaColor.textPrimary)
                            .padding(.horizontal, WurdaSpace.s3)
                            .frame(minHeight: 32)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(withPhotoOnly ? WurdaColor.textPrimary : WurdaColor.bgCard)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(withPhotoOnly ? WurdaColor.textPrimary : WurdaColor.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(withPhotoOnly ? .isSelected : [])

                    Menu {
                        ForEach(InscriptionRegionFilter.allCases) { region in
                            Button {
                                selectedRegion = region
                            } label: {
                                if selectedRegion == region {
                                    Label(region.title, systemImage: "checkmark")
                                } else {
                                    Text(region.title)
                                }
                            }
                        }
                    } label: {
                        Text(selectedRegion == .all ? "Region" : selectedRegion.title)
                            .font(WurdaTypography.small.weight(.semibold))
                            .foregroundStyle(selectedRegion == .all ? WurdaColor.textPrimary : WurdaColor.bgCard)
                            .lineLimit(1)
                            .padding(.horizontal, WurdaSpace.s3)
                            .frame(minHeight: 32)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(selectedRegion == .all ? WurdaColor.bgCard : WurdaColor.textPrimary)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(selectedRegion == .all ? WurdaColor.border : WurdaColor.textPrimary, lineWidth: 1)
                            )
                    }
                    #if os(macOS)
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    #endif
                    .accessibilityLabel("Region filter, \(selectedRegion.title)")
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.top, WurdaSpace.s2)
            .padding(.bottom, WurdaSpace.s3)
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
                VStack(spacing: WurdaSpace.s2) {
                    Text("Unable to load inscriptions")
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.textPrimary)
                    Text(error)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                .padding(WurdaSpace.s4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filtered.isEmpty {
                Text("No inscriptions match the current filters.")
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .padding(WurdaSpace.s5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filtered) { item in
                            if useSplitLayout {
                                let isSelected = store.selectedInscriptionId == item.id
                                Button {
                                    store.selectedInscriptionId = item.id
                                } label: {
                                    inscriptionRow(item, isSelected: isSelected)
                                }
                                .buttonStyle(.plain)
                            } else {
                                NavigationLink(value: item.id) {
                                    inscriptionRow(item, isSelected: false)
                                }
                                .buttonStyle(.plain)
                            }
                            Divider()
                                .overlay(WurdaColor.border.opacity(0.6))
                                .padding(.leading, WurdaSpace.s4 + 60 + WurdaSpace.s3)
                        }

                        Text("Based on Samnordisk runtextdatabas (Rundata, ODbL) and RuneS-Datenbank (CC BY-SA 4.0).")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, WurdaSpace.s4)
                            .padding(.vertical, WurdaSpace.s4)
                    }
                }
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .background(WurdaColor.bgPage)
    }

    private var isFiltered: Bool {
        selectedAge != .all || selectedRegion != .all || withPhotoOnly || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var countText: String {
        let total = store.allInscriptions.count
        if total == 0 {
            return ""
        }
        if isFiltered {
            return "\(InscriptionsFormatting.formatCount(filtered.count)) of \(InscriptionsFormatting.formatCount(total))"
        }
        return "\(InscriptionsFormatting.formatCount(total)) inscriptions"
    }

    private func ageChip(_ age: InscriptionAgeFilter) -> some View {
        let isSelected = selectedAge == age
        return Button {
            selectedAge = age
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
            InscriptionRowThumbnailView(fileURL: item.thumbnailURL, size: 60)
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

                if item.rowRunesLine.isRunes {
                    let glyph = item.isStaveless
                        ? StavelessFont.displayText(item.rowRunesLine.text)
                        : item.rowRunesLine.text
                    Text(glyph)
                        .runatalRunicFont(
                            scriptId: item.isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                            baseSize: 17,
                            relativeTo: .body
                        )
                        .foregroundStyle(WurdaColor.textPrimary)
                        .lineLimit(1)
                } else if !item.rowRunesLine.text.isEmpty {
                    Text(item.rowRunesLine.text)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, WurdaSpace.s4)
        .padding(.vertical, WurdaSpace.s3)
        .background(isSelected ? WurdaColor.bgSurface : Color.clear)
        .contentShape(Rectangle())
    }

    private func recomputeFilterAsync() async {
        let items = store.allInscriptions
        let q = query
        let age = selectedAge
        let region = selectedRegion
        let photoOnly = withPhotoOnly
        let next = await Task.detached(priority: .userInitiated) {
            InscriptionsCatalog.filter(items, query: q, age: age, region: region, withPhotoOnly: photoOnly)
        }.value
        guard !Task.isCancelled else { return }
        applyFiltered(next)
    }

    private func recomputeFilter() {
        let next = InscriptionsCatalog.filter(
            store.allInscriptions,
            query: query,
            age: selectedAge,
            region: selectedRegion,
            withPhotoOnly: withPhotoOnly
        )
        applyFiltered(next)
    }

    private func applyFiltered(_ next: [IndexedInscription]) {
        filtered = next
        if useSplitLayout, let current = store.selectedInscriptionId, !next.contains(where: { $0.id == current }) {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !withPhotoOnly && selectedAge == .all && selectedRegion == .all {
                store.selectedInscriptionId = next.first(where: { $0.id == "dr-42" })?.id ?? next.first?.id
            }
        }
    }
}

public struct InscriptionDetailView: View {
    @Environment(RunatalStore.self) private var store
    public let inscriptionId: String
    public let showInlineTitle: Bool

    @State private var inscription: InscriptionResult?
    @State private var photoContent: InscriptionPhotoContent = .none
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

        // Photo first when bundled locally
        #if !os(watchOS)
        if case .photos(let items) = photoContent, !items.isEmpty {
            InscriptionHeroPhotoView(
                signum: ins.signum,
                photos: items,
                maxImageHeight: 360,
                availableWidth: availableWidth
            )
        }
        #endif

        // Dark rune hero panel with completeness check
        runeHeroPanel(ins)

        // English translation card right under runes (matching inscription.png)
        if let english = ins.readings.first(where: { $0.kind == "english" || $0.kind == "translation_en" }) {
            let isNorwegian = english.text.trimmingCharacters(in: .whitespaces).hasPrefix("[Norska]")
            let rawText = isNorwegian
                ? english.text.replacingOccurrences(of: "[Norska]", with: "").trimmingCharacters(in: .whitespaces)
                : english.text
            let bodyText = InscriptionsFormatting.cleanSideMarkers(rawText)
            SectionCard(title: isNorwegian ? "Norwegian (Rundata)" : "Translation") {
                Text(bodyText)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if !os(watchOS)
                    .textSelection(.enabled)
                    #endif
            }
        }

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

        // External link card for archive links or Wikimedia-only photos
        #if !os(watchOS)
        if case .linkOnly(let link) = photoContent {
            SectionCard(title: "Photos") {
                Text(InscriptionHeroPhotoView.underlinedLinks(InscriptionPhotoCaptionBuilder.linkNotice(for: link)))
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .tint(WurdaColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        #endif

        // Source attribution
        sourcesCard(ins)
    }

    private func runeHeroPanel(_ ins: InscriptionResult) -> some View {
        let cleanTranslit = InscriptionsFormatting.cleanRundataText(ins.transliteration)
        let display = InscriptionRuneCompleteness.displayLine(
            transliteration: ins.transliteration,
            runes: ins.runes,
            fallbackTransliteration: cleanTranslit
        )
        let isStaveless = ins.runeVariant?.contains(where: { $0.contains("staveless") }) == true
        let shownText = (display.isRunes && isStaveless)
            ? StavelessFont.displayText(display.text)
            : display.text

        return VStack(alignment: .leading, spacing: WurdaSpace.s2) {
            if !shownText.isEmpty {
                if display.isRunes {
                    Text(shownText)
                        .runatalRunicFont(
                            scriptId: isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                            baseSize: 26,
                            relativeTo: .title2
                        )
                        .foregroundStyle(WurdaColor.runePanelFg)
                        #if !os(watchOS)
                        .textSelection(.enabled)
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

            if let proposed = InscriptionsFormatting.proposedReadings[ins.id] {
                Text(proposed)
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.runePanelFg)
                RunatalStatusPill("proposed reading")
            }

            if let notice = display.notice {
                Text(notice)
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
        loadError = nil
        inscription = nil
        photoContent = .none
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
            }
        } catch {
            if !Task.isCancelled {
                loadError = "Could not open this inscription."
            }
        }
    }
}
