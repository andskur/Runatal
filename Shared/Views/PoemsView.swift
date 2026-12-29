import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct PoemsView: View {
    @Environment(RunatalStore.self) private var store
    public let useSplitLayout: Bool

    public init(useSplitLayout: Bool) {
        self.useSplitLayout = useSplitLayout
    }

    public var body: some View {
        if useSplitLayout {
            HStack(spacing: 0) {
                poemList
                    .frame(minWidth: 240, idealWidth: 280, maxWidth: 320)
                Divider()
                NavigationStack(path: splitTailBinding) {
                    Group {
                        if let root = splitRootRoute {
                            RunatalRouteDestinationView(
                                route: root,
                                sideBySidePoems: true,
                                showInlineInscriptionTitle: true
                            )
                        } else {
                            ContentUnavailableView("Select a poem", systemImage: "text.alignleft")
                        }
                    }
                    .runatalRouteDestinations(
                        sideBySidePoems: true,
                        showInlineInscriptionTitle: true
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(WurdaColor.bgPage)
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        } else {
            ScrollView {
                SectionCard {
                    ForEach(Array(store.poemSummaries.enumerated()), id: \.element.id) { idx, summary in
                        if idx > 0 {
                            Divider()
                        }
                        NavigationLink(value: AppRoute.poem(id: summary.id, stanzaId: nil)) {
                            poemRow(summary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(WurdaSpace.s4)
            }
            .background(WurdaColor.bgPage)
            .scrollContentBackground(.hidden)
            .navigationTitle("Poems")
        }
    }

    private var splitRootRoute: AppRoute? {
        store.poemsPath.first ?? store.defaultSplitRoot(for: .poems)
    }

    private var splitTailBinding: Binding<[AppRoute]> {
        Binding(
            get: { Array(store.poemsPath.dropFirst()) },
            set: { newTail in
                if let root = splitRootRoute {
                    store.setPath([root] + newTail, for: .poems)
                } else {
                    store.setPath(newTail, for: .poems)
                }
            }
        )
    }

    private var poemList: some View {
        List(selection: Binding<String?>(
            get: { store.selectedPoemId },
            set: { if let id = $0 { store.selectSplitRoot(.poem(id: id, stanzaId: nil), for: .poems) } }
        )) {
            ForEach(store.poemSummaries, id: \.id) { summary in
                VStack(alignment: .leading, spacing: 2) {
                    Text(shortTitle(summary))
                        .font(WurdaTypography.bodySemibold)
                    Text("\(summary.stanzaCount) stanzas")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
                .tag(summary.id)
                .padding(.vertical, 4)
            }
        }
        .scrollContentBackground(.hidden)
        .background(WurdaColor.bgPage)
        .navigationTitle("Poems")
    }

    private func poemRow(_ summary: LorePoemSummary) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                Text(shortTitle(summary))
                    .font(WurdaTypography.heading)
                    .foregroundStyle(WurdaColor.textPrimary)
                if let firstLine = store.loadedPoems[summary.id]?.stanzas.first?.editionText {
                    Text(RunatalStore.firstVerseLine(firstLine))
                        .font(WurdaTypography.lemmaForm)
                        .foregroundStyle(WurdaColor.textSecondary)
                        .lineLimit(1)
                }
                Text("\(summary.stanzaCount) stanzas")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote)
                .foregroundStyle(WurdaColor.textMuted)
        }
        .padding(.vertical, WurdaSpace.s1)
        .contentShape(Rectangle())
    }

    private func shortTitle(_ s: LorePoemSummary) -> String {
        s.name.replacingOccurrences(of: " Rune Poem", with: "")
    }
}

public struct PoemDetailView: View {
    @Environment(RunatalStore.self) private var store
    public let poem: LorePoem
    public let sideBySide: Bool
    public let initialStanzaId: String?

    @State private var didScrollToInitialStanza = false

    public init(poem: LorePoem, sideBySide: Bool, initialStanzaId: String? = nil) {
        self.poem = poem
        self.sideBySide = sideBySide
        self.initialStanzaId = initialStanzaId
    }

    private var modeBinding: Binding<PoemDisplayMode> {
        Binding(
            get: { store.poemDisplayMode(for: poem.id) },
            set: { store.setPoemDisplayMode($0, for: poem.id) }
        )
    }

    private var mode: PoemDisplayMode {
        store.poemDisplayMode(for: poem.id)
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let native = poem.nativeName, !native.isEmpty {
                            Text("\(native) · \(poem.stanzas.count) stanzas")
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        } else {
                            Text("\(poem.language) · \(poem.date) · \(poem.stanzas.count) stanzas")
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                        if let credit = thirdPartyCredit {
                            HStack(spacing: WurdaSpace.s1) {
                                Text("© \(credit.name), used with permission")
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textMuted)
                                if let urlStr = credit.url, let url = URL(string: urlStr) {
                                    Link("Source", destination: url)
                                        .font(WurdaTypography.small)
                                        .foregroundStyle(WurdaColor.accent)
                                }
                            }
                        }
                    }

                    if !sideBySide {
                        Picker("Text", selection: modeBinding) {
                            ForEach(PoemDisplayMode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if sideBySide {
                        HStack {
                            Text("Original")
                                .wurdaSectionHeadingStyle()
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("Translation")
                                .wurdaSectionHeadingStyle()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.leading, 40)
                    }

                    ForEach(poem.stanzas, id: \.id) { stanza in
                        stanzaRow(stanza)
                            .id(stanza.id)
                        Divider()
                    }

                    // Manuscript and edition at the end
                    VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                        Text("Manuscript and edition")
                            .wurdaSectionHeadingStyle()
                            .accessibilityAddTraits(.isHeader)
                        ForEach(poem.manuscripts, id: \.id) { ms in
                            Text("\(ms.name) (\(ms.status))")
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                        let edTitle = RunatalStore.sourceTitle(for: poem.edition.workId, in: store.poemSources) ?? poem.edition.workId
                        Text("\(edTitle), \(poem.edition.locator) (\(poem.edition.licence))")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    .padding(.top, WurdaSpace.s2)
                }
                .padding(WurdaSpace.s4)
            }
            .onAppear {
                guard !didScrollToInitialStanza, let target = initialStanzaId else { return }
                didScrollToInitialStanza = true
                Task { @MainActor in
                    proxy.scrollTo(target, anchor: .top)
                }
            }
        }
        .background(WurdaColor.bgPage)
        .navigationTitle(poem.name)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(sideBySide ? .inline : .large)
        #endif
    }

    private var thirdPartyCredit: (name: String, url: String?)? {
        for st in poem.stanzas {
            if let tr = st.translations["en"], let credit = tr.credit, !credit.isEmpty {
                let shortName = credit.components(separatedBy: " (").first ?? credit
                return (shortName, tr.sourceUrl)
            }
        }
        return nil
    }

    @ViewBuilder
    private func stanzaRow(_ stanza: LoreStanza) -> some View {
        let runeText = stanza.runes.compactMap(\.runeInSource).joined(separator: " ")
        let tr = stanza.translations["en"]

        HStack(alignment: .top, spacing: WurdaSpace.s3) {
            Text(runeText)
                .wurdaRunicFont(baseSize: 24, relativeTo: .title3)
                .foregroundStyle(WurdaColor.textPrimary)
                .frame(minWidth: 30, alignment: .leading)

            if sideBySide {
                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Text(RunatalStore.formatVerse(stanza.editionText))
                        .font(WurdaTypography.lemmaList)
                        .foregroundStyle(WurdaColor.textPrimary)
                    stanzaNotes(stanza)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                translationBlock(tr)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    if mode == .both || mode == .original {
                        Text(RunatalStore.formatVerse(stanza.editionText))
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.textPrimary)
                    }
                    if mode == .both || mode == .translation {
                        translationBlock(tr)
                    }
                    stanzaNotes(stanza)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, WurdaSpace.s1)
    }

    @ViewBuilder
    private func translationBlock(_ tr: LoreTranslation?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let text = tr?.text, !text.isEmpty {
                Text(text)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
            } else if let note = tr?.note, !note.isEmpty {
                Text(note)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            if let nt = tr?.noteTranslation, !nt.isEmpty {
                Text("Note: \(nt)")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
        }
    }

    @ViewBuilder
    private func stanzaNotes(_ stanza: LoreStanza) -> some View {
        if !stanza.stanzaNotes.isEmpty {
            let noteSummary = stanza.stanzaNotes.map { $0.text }.joined(separator: ", ")
            Text(noteSummary)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textMuted)
        }
        if !stanza.variants.isEmpty {
            ForEach(Array(stanza.variants.enumerated()), id: \.offset) { _, v in
                Text("Variant: \(v.reading)")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
        }
    }
}
