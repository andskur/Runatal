import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RuneDetailView: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    public let block: RuneBlock

    public init(block: RuneBlock) {
        self.block = block
    }

    public var body: some View {
        let name = RunatalStore.primaryName(for: block)
        let kennings = block.kennings.filter { $0.kind == "kenning" }
        let otherLinks = store.otherAlphabetLinks(for: block)
        let matchingFinds = store.inscriptionsMentioning(letterId: block.letterId)
        let totalInScript = store.letters(for: block.scriptId).count
        let indexInScript = (store.letters(for: block.scriptId).firstIndex(where: { $0.id == block.letterId }) ?? 0) + 1

        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                // Dark rune hero panel matching RuneFe.png / RuneThurs.png
                heroPanel(name: name, index: indexInScript, total: totalInScript)

                if let meaning = block.meaning, meaning.status == "disputed" || meaning.status == "unknown" {
                    disputedSection(meaning)
                }

                if !block.stanzas.isEmpty {
                    runePoemsSection(block.stanzas)
                }

                if !kennings.isEmpty {
                    kenningsSection(kennings)
                }

                if !otherLinks.isEmpty {
                    otherAlphabetsSection(otherLinks)
                }

                if !matchingFinds.isEmpty {
                    inscriptionsSection(matchingFinds)
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle(name)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func heroPanel(name: String, index: Int, total: Int) -> some View {
        let gloss = block.meaning?.meanings["en"]?.gloss
        let status = block.meaning?.status
        let primaryEntry = RunatalStore.primaryNameEntry(for: block)
        let uncertainName = primaryEntry?.uncertain ?? false
        let isDescriptionName = primaryEntry?.description ?? false
        let sounds = block.sounds.joined(separator: ", ")

        let stackLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: WurdaSpace.s2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: WurdaSpace.s4))

        return stackLayout {
            Text(block.char ?? "")
                .font(WurdaTypography.custom(WurdaFonts.notoSansRunic, size: 60, relativeTo: .largeTitle))
                .foregroundStyle(WurdaColor.runePanelFg)
                .frame(minWidth: 68, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                .accessibilityLabel("Rune \(name.replacingOccurrences(of: "*", with: ""))")

            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: WurdaSpace.s2) {
                        Text(name)
                            .font(WurdaTypography.headwordCompact)
                            .foregroundStyle(WurdaColor.runePanelFg)
                        if uncertainName {
                            RunatalStatusPill("uncertain")
                        }
                        if isDescriptionName {
                            RunatalStatusPill("description")
                        }
                    }
                    VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                        Text(name)
                            .font(WurdaTypography.headwordCompact)
                            .foregroundStyle(WurdaColor.runePanelFg)
                        if uncertainName {
                            RunatalStatusPill("uncertain")
                        }
                        if isDescriptionName {
                            RunatalStatusPill("description")
                        }
                    }
                }
                if let gloss, !gloss.isEmpty {
                    Text(gloss)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.runePanelFg.opacity(0.92))
                } else if status == "disputed" {
                    Text("Meaning disputed")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                }
                Text("\(RunatalStore.scriptDisplayLabel(for: block.scriptId)) · Sound: \(sounds)")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.runePanelMeta)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: WurdaSpace.s2) {
                        Text("Rune \(index) of \(total)")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.runePanelMeta)
                        if let status, !status.isEmpty {
                            RunatalStatusPill(status, isAttested: status == "attested")
                        }
                    }
                    VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                        Text("Rune \(index) of \(total)")
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.runePanelMeta)
                        if let status, !status.isEmpty {
                            RunatalStatusPill(status, isAttested: status == "attested")
                        }
                    }
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
        }
        .padding(WurdaSpace.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.runePanelBg)
        )
    }

    private func disputedSection(_ meaning: LoreMeaning) -> some View {
        SectionCard(title: meaning.status == "unknown" ? "Unknown meaning" : "Disputed meaning") {
            if let reason = meaning.unknownReason, !reason.isEmpty {
                Text(reason)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
            ForEach(Array(meaning.competingExplanations.enumerated()), id: \.offset) { idx, exp in
                if idx > 0 {
                    Divider()
                }
                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    Text(exp.proposal)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                    Text(exp.proposedBy)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
        }
    }

    private func runePoemsSection(_ stanzas: [LoreStanzaMatch]) -> some View {
        SectionCard(title: "Rune poems") {
            ForEach(Array(stanzas.enumerated()), id: \.element.stanza.id) { idx, match in
                if idx > 0 {
                    Divider()
                }
                let tr = match.stanza.translations["en"]
                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(match.poemName.replacingOccurrences(of: " Rune Poem", with: ""))
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.textMuted)
                        Spacer()
                        Button("Open poem") {
                            store.openPoem(id: match.poemId)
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
        }
    }

    private func kenningsSection(_ kennings: [LoreKenning]) -> some View {
        SectionCard(title: "Kennings") {
            ForEach(Array(kennings.enumerated()), id: \.element.id) { idx, k in
                if idx > 0 {
                    Divider()
                }
                HStack(alignment: .top, spacing: WurdaSpace.s3) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.normalised)
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.textPrimary)
                        if let lit = k.translations["en"]?.literal {
                            Text(lit)
                                .font(WurdaTypography.small)
                                .foregroundStyle(WurdaColor.textSecondary)
                        }
                    }
                    Spacer()
                    Text(kenningSourceLabel(k))
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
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
                        Text(link.runeChar ?? "")
                            .wurdaRunicFont(baseSize: 22, relativeTo: .title3)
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
                        if link.isUncertainName {
                            RunatalStatusPill("uncertain")
                        } else if let status = link.status, !status.isEmpty {
                            RunatalStatusPill(status, isAttested: status == "attested")
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func inscriptionsSection(_ finds: [LoadedFind]) -> some View {
        SectionCard(title: "Inscriptions") {
            ForEach(Array(finds.enumerated()), id: \.element.id) { idx, find in
                if idx > 0 {
                    Divider()
                }
                VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                    if let runes = find.inscription.runes, !runes.isEmpty {
                        Text(runes)
                            .wurdaRunicFont(baseSize: 18, relativeTo: .body)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .lineLimit(2)
                    }
                    Text("\(find.spec.displayTitle) (\(find.inscription.signum))")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textSecondary)
                }
            }
        }
    }

    private func kenningSourceLabel(_ k: LoreKenning) -> String {
        if let sid = k.stanzaId {
            if sid.hasPrefix("icelandic.") { return "Icelandic" }
            if sid.hasPrefix("norwegian.") { return "Norwegian" }
            if sid.hasPrefix("old-english.") { return "Old English" }
        }
        return k.inscriptionSignum ?? ""
    }
}
