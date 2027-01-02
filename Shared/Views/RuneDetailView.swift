import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

public struct RuneDetailView: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var copiedStaveless = false
    @State private var showAllPoems = false
    @State private var showAllManuscriptKennings = false
    @State private var loadedLetterId: String?
    public let block: RuneBlock

    public init(block: RuneBlock) {
        self.block = block
    }

    public var body: some View {
        let name = RunatalStore.primaryName(for: block)
        let stanzaGroups = store.resolvedStanzas(for: block)
        let kennings = store.presentedKennings(for: block)
        let otherLinks = store.otherAlphabetLinks(for: block)
        let totalInscriptions = store.inscriptionCount(for: block)
        let exampleInscriptions = store.topInscriptions(for: block, limit: 3)
        let totalInScript = store.letters(for: block.scriptId).count
        let indexInScript = (store.letters(for: block.scriptId).firstIndex(where: { $0.id == block.letterId }) ?? 0) + 1
        let hasMeaningCard = block.meaning != nil || store.derivedOriginLink(for: block) != nil

        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                heroPanel(name: name, index: indexInScript, total: totalInScript)

                if hasMeaningCard {
                    meaningSection(for: block)
                }

                if totalInscriptions > 0 && !exampleInscriptions.isEmpty {
                    inscriptionsSection(examples: exampleInscriptions, totalCount: totalInscriptions)
                }

                if !stanzaGroups.own.isEmpty || !stanzaGroups.related.isEmpty {
                    runePoemsSection(own: stanzaGroups.own, related: stanzaGroups.related)
                }

                if !kennings.isEmpty {
                    kenningsSection(kennings)
                }

                if !otherLinks.isEmpty {
                    otherAlphabetsSection(otherLinks)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle(name)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: block.letterId) {
            if loadedLetterId != block.letterId {
                if loadedLetterId != nil {
                    showAllPoems = false
                    showAllManuscriptKennings = false
                }
                loadedLetterId = block.letterId
            }
            await store.ensureInscriptionsLoaded()
        }
    }

    private func heroPanel(name: String, index: Int, total: Int) -> some View {
        let sounds = block.sounds.joined(separator: ", ")
        let isStaveless = StavelessFont.isStavelessScript(block.scriptId)
        let glyph = isStaveless ? StavelessFont.displayText(block.char ?? "") : (block.char ?? "")

        let stackLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: WurdaSpace.s2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: WurdaSpace.s4))

        return VStack(alignment: .leading, spacing: WurdaSpace.s3) {
            stackLayout {
                Text(glyph)
                    .runatalRunicFont(scriptId: block.scriptId, baseSize: 60, relativeTo: .largeTitle)
                    .foregroundStyle(WurdaColor.runePanelFg)
                    .frame(minWidth: 68, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                    .accessibilityLabel("Rune \(name.replacingOccurrences(of: "*", with: ""))")

                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Text(name)
                        .font(WurdaTypography.headwordCompact)
                        .foregroundStyle(WurdaColor.runePanelFg)
                    Text(sounds.isEmpty
                         ? RunatalStore.scriptDisplayLabel(for: block.scriptId)
                         : "\(RunatalStore.scriptDisplayLabel(for: block.scriptId)) · Sound: \(sounds)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                    Text("Rune \(index) of \(total)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                }
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
            }

            if isStaveless, !glyph.isEmpty {
                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Button {
                        copyText(glyph)
                        copiedStaveless = true
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copiedStaveless = false
                        }
                    } label: {
                        Label(copiedStaveless ? "Copied" : "Copy rune", systemImage: copiedStaveless ? "checkmark" : "doc.on.doc")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.runePanelFg)
                    }
                    .buttonStyle(.plain)

                    if copiedStaveless {
                        Text(StavelessFont.copyNotice)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.runePanelMeta)
                    }
                }
            }
        }
        .padding(WurdaSpace.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.runePanelBg)
        )
    }

    @ViewBuilder
    private func meaningSection(for block: RuneBlock) -> some View {
        if let meaning = block.meaning {
            let cleanedGloss = RuneGlossFormatter.clean(meaning.meanings["en"]?.gloss)
            let explanations = meaning.competingExplanations
            SectionCard(title: "Meaning") {
                if let cleanedGloss {
                    Text(cleanedGloss)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if cleanedGloss == nil && explanations.isEmpty {
                    Text("No agreed meaning.")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                    if let reason = meaning.unknownReason, !reason.isEmpty {
                        Text(reason)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if !explanations.isEmpty {
                    ForEach(Array(explanations.enumerated()), id: \.offset) { idx, exp in
                        if idx > 0 || cleanedGloss != nil {
                            Divider()
                        }
                        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                            Text(exp.proposal)
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            if explanations.count > 1 || !exp.proposedBy.isEmpty {
                                Text(exp.proposedBy)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textMuted)
                            }
                        }
                    }
                }
            }
        } else if let origin = store.derivedOriginLink(for: block) {
            let baseChar = origin.base.char ?? ""
            let baseName = RunatalStore.primaryName(for: origin.base)
            let note = (origin.link.note ?? "").lowercased()
            let labelPrefix: String = {
                if note.contains("dotted") { return "Dotted form of" }
                if note.contains("reversed variant") { return "Reversed variant of" }
                return "Derived from"
            }()

            SectionCard(title: "Meaning") {
                Button {
                    store.openRune(letterId: origin.base.letterId)
                } label: {
                    HStack(spacing: WurdaSpace.s2) {
                        HStack(spacing: 4) {
                            Text(labelPrefix)
                                .font(WurdaTypography.body)
                                .foregroundStyle(WurdaColor.textPrimary)
                            Text(baseChar)
                                .runatalRunicFont(scriptId: origin.base.scriptId, baseSize: 18, relativeTo: .body)
                                .foregroundStyle(WurdaColor.accent)
                            Text("\(baseName).")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.accent)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func inscriptionsSection(examples: [IndexedInscription], totalCount: Int) -> some View {
        let targetChar = block.char ?? ""
        return SectionCard {
            HStack(alignment: .firstTextBaseline) {
                Text("Inscriptions")
                    .wurdaSectionHeadingStyle()
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Show all \(InscriptionsFormatting.formatCount(totalCount))") {
                    store.openRuneInscriptions(letterId: block.letterId)
                }
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.accent)
                .buttonStyle(.plain)
            }

            ForEach(Array(examples.enumerated()), id: \.element.id) { idx, item in
                if idx > 0 {
                    Divider()
                }
                Button {
                    store.openInscription(id: item.id)
                } label: {
                    HStack(alignment: .center, spacing: WurdaSpace.s3) {
                        #if !os(watchOS)
                        InscriptionRowThumbnailView(
                            fileURL: item.thumbnailURL,
                            placeholderKind: item.placeholderKind,
                            size: 56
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
                                    .lineLimit(1)
                            }
                            if let runes = item.runesText, !runes.isEmpty {
                                let attr = RuneSnippetFormatter.highlightedSnippet(
                                    runes: runes,
                                    targetChar: targetChar,
                                    isStaveless: item.isStaveless
                                )
                                Text(attr)
                                    .runatalRunicFont(
                                        scriptId: item.isStaveless ? "younger-futhark.staveless" : block.scriptId,
                                        baseSize: 17,
                                        relativeTo: .body
                                    )
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(
                    [item.signum, item.metadataLine, item.hasPhoto ? "has a photo" : nil]
                        .compactMap { $0 }
                        .filter { !$0.isEmpty }
                        .joined(separator: ", ")
                )
            }
        }
    }

    private func runePoemsSection(own: [RuneStanzaEntry], related: [RuneStanzaEntry]) -> some View {
        let combined = own + related
        let visible = showAllPoems ? combined : Array(combined.prefix(2))
        let isElderOnlyRelated = block.scriptId == "elder-futhark" && own.isEmpty && !related.isEmpty

        return SectionCard(title: "Rune poems") {
            if isElderOnlyRelated {
                Text("About the later forms of this rune")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }

            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, entry in
                let prevIsOwn = idx > 0 ? visible[idx - 1].isOwn : true
                if !entry.isOwn && prevIsOwn && !own.isEmpty {
                    Divider()
                    Text("Related")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WurdaColor.textMuted)
                } else if idx > 0 {
                    Divider()
                }
                stanzaBlock(entry)
            }

            if combined.count > 2 && !showAllPoems {
                Divider()
                Button("Show all \(combined.count)") {
                    showAllPoems = true
                }
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.accent)
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func stanzaBlock(_ entry: RuneStanzaEntry) -> some View {
        let match = entry.match
        let tr = match.stanza.translations["en"]
        let shortPoem = match.poemName.replacingOccurrences(of: " Rune Poem", with: "")
        let isStaveless = StavelessFont.isStavelessScript(entry.sourceScriptId)
        let glyph = isStaveless ? StavelessFont.displayText(entry.sourceRuneChar) : entry.sourceRuneChar

        return VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 4) {
                    Text("\(shortPoem) ·")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                    if !glyph.isEmpty {
                        Text(glyph)
                            .runatalRunicFont(scriptId: entry.sourceScriptId, baseSize: 13, relativeTo: .caption)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    Text(entry.sourceRuneName)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
                Spacer()
                Button("Open poem") {
                    store.openPoem(id: match.poemId, stanzaId: match.stanza.id)
                }
                .font(WurdaTypography.label)
                .foregroundStyle(WurdaColor.accent)
                .buttonStyle(.plain)
            }
            Text(RunatalStore.formatVerse(match.stanza.editionText))
                .font(WurdaTypography.lemmaForm)
                .foregroundStyle(WurdaColor.textPrimary)
            if let text = tr?.text, !text.isEmpty {
                Text(text)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            } else if let note = tr?.note, !note.isEmpty {
                Text(note)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            if let credit = tr?.credit, !credit.isEmpty {
                HStack(spacing: WurdaSpace.s1) {
                    Text("© \(credit.components(separatedBy: " (").first ?? credit), used with permission")
                        .font(WurdaTypography.label)
                        .foregroundStyle(WurdaColor.textMuted)
                    if let urlStr = tr?.sourceUrl, let url = URL(string: urlStr) {
                        Link("Source", destination: url)
                            .font(WurdaTypography.label)
                            .foregroundStyle(WurdaColor.accent)
                    }
                }
            }
        }
    }

    private func kenningsSection(_ presentation: RuneKenningsPresentation) -> some View {
        let visibleManuscripts = presentation.visibleManuscriptRows(showAll: showAllManuscriptKennings, limit: 3)

        return SectionCard(title: "Kennings") {
            if presentation.isElderOnlyRelated {
                Text(RuneKenningsPresentation.elderLaterFormsSubtitle)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }

            ForEach(Array(presentation.kenningRows.enumerated()), id: \.element.id) { idx, row in
                if idx > 0 {
                    Divider()
                }
                kenningRowView(row, isVariant: false)
                ForEach(row.variants) { variant in
                    kenningRowView(variant, isVariant: true)
                }
            }

            if !presentation.descriptionRows.isEmpty {
                if !presentation.kenningRows.isEmpty {
                    Divider()
                }
                Text("Descriptions")
                    .font(WurdaTypography.label)
                    .foregroundStyle(WurdaColor.textMuted)
                    .textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(presentation.descriptionRows.enumerated()), id: \.element.id) { idx, row in
                    if idx > 0 {
                        Divider()
                    }
                    kenningRowView(row, isVariant: false)
                    ForEach(row.variants) { variant in
                        kenningRowView(variant, isVariant: true)
                    }
                }
            }

            if !presentation.manuscriptRows.isEmpty {
                if presentation.hasPoemOrInscriptionRows {
                    Divider()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Later manuscripts")
                        .font(WurdaTypography.bodySemibold)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(RuneKenningsPresentation.laterManuscriptsSubtitle)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
                ForEach(Array(visibleManuscripts.enumerated()), id: \.element.id) { idx, row in
                    if idx > 0 {
                        Divider()
                    }
                    kenningRowView(row, isVariant: false)
                }
                if presentation.totalManuscriptCount > 3 {
                    Button(showAllManuscriptKennings ? "Show fewer" : "Show all \(presentation.totalManuscriptCount)") {
                        showAllManuscriptKennings.toggle()
                    }
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.accent)
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func kenningRowView(_ row: PresentedKenningRow, isVariant: Bool) -> some View {
        HStack(alignment: .top, spacing: WurdaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.phrase)
                    .font(isVariant ? WurdaTypography.small.weight(.semibold) : WurdaTypography.bodySemibold)
                    .foregroundStyle(isVariant ? WurdaColor.textSecondary : WurdaColor.textPrimary)
                if let meaning = row.meaning, !meaning.isEmpty {
                    Text(meaning)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
            Spacer(minLength: WurdaSpace.s2)
            VStack(alignment: .trailing, spacing: 2) {
                ForEach(row.sources) { source in
                    kenningSourceLinkView(source)
                }
            }
        }
        .padding(.leading, isVariant ? WurdaSpace.s3 : 0)
    }

    @ViewBuilder
    private func kenningSourceLinkView(_ source: KenningSourceLink) -> some View {
        switch source {
        case .poem(let poemId, let stanzaId, let label):
            Button(label) {
                store.openPoem(id: poemId, stanzaId: stanzaId)
            }
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.accent)
            .buttonStyle(.plain)
        case .inscription(let id, let label):
            Button(label) {
                store.openInscription(id: id)
            }
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.accent)
            .buttonStyle(.plain)
        case .manuscript(let urlString, let label):
            if let url = URL(string: urlString), !urlString.isEmpty {
                Link(label, destination: url)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.accent)
            } else {
                Text(label)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
        }
    }

    private func otherAlphabetsSection(_ links: [ResolvedRuneLink]) -> some View {
        SectionCard(title: "Other alphabets") {
            ForEach(Array(links.enumerated()), id: \.element.id) { idx, link in
                if idx > 0 {
                    Divider()
                }
                Button {
                    store.openRune(letterId: link.letterId)
                } label: {
                    HStack(spacing: WurdaSpace.s3) {
                        Text(StavelessFont.isStavelessScript(link.scriptId)
                             ? StavelessFont.displayText(link.runeChar ?? "")
                             : (link.runeChar ?? ""))
                            .runatalRunicFont(scriptId: link.scriptId, baseSize: 22, relativeTo: .title3)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(link.name ?? link.letterId)
                                .font(WurdaTypography.lemmaList)
                                .foregroundStyle(WurdaColor.textPrimary)
                            Text(link.scriptDisplayName)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                            .foregroundStyle(WurdaColor.textMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func copyText(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
