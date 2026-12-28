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
        let sourceLines = runeSourceLines(for: block)

        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                // Dark rune hero panel matching RuneFe.png / RuneThurs.png
                heroPanel(name: name, index: indexInScript, total: totalInScript)

                if let meaning = block.meaning,
                   (meaning.status == "disputed" || meaning.status == "unknown"),
                   ((meaning.unknownReason?.isEmpty == false) || !meaning.competingExplanations.isEmpty) {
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

                if !sourceLines.isEmpty {
                    sourcesSection(sourceLines)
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
                    Text(sounds.isEmpty
                         ? RunatalStore.scriptDisplayLabel(for: block.scriptId)
                         : "\(RunatalStore.scriptDisplayLabel(for: block.scriptId)) · Sound: \(sounds)")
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

    private func inscriptionsSection(_ links: [RuneInscriptionLink]) -> some View {
        SectionCard(title: "Inscriptions") {
            ForEach(Array(links.enumerated()), id: \.element.id) { idx, link in
                if idx > 0 {
                    Divider()
                }
                Button {
                    store.openInscription(id: link.id)
                } label: {
                    HStack(spacing: WurdaSpace.s3) {
                        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                            if link.rowRunesLine.isRunes {
                                Text(link.isStaveless ? StavelessFont.displayText(link.rowRunesLine.text) : link.rowRunesLine.text)
                                    .runatalRunicFont(
                                        scriptId: link.isStaveless ? "younger-futhark.staveless" : "elder-futhark",
                                        baseSize: 18,
                                        relativeTo: .body
                                    )
                                    .foregroundStyle(WurdaColor.textPrimary)
                                    .lineLimit(2)
                            } else if !link.rowRunesLine.text.isEmpty {
                                Text(link.rowRunesLine.text)
                                    .font(WurdaTypography.small)
                                    .foregroundStyle(WurdaColor.textSecondary)
                                    .lineLimit(2)
                            }
                            Text("\(link.displayTitle) (\(link.signum))")
                                .font(WurdaTypography.body)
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

    private func sourcesSection(_ lines: [String]) -> some View {
        SectionCard(title: "Sources") {
            ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                if idx > 0 {
                    Divider()
                }
                Text(line)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
            }
        }
    }

    private func runeSourceLines(for block: RuneBlock) -> [String] {
        var lines: [String] = []
        var seen = Set<String>()
        if let works = store.runeSourcesById[block.letterId] {
            for w in works {
                let text = "\(w.author) (\(w.year)), \(w.title)"
                if seen.insert(text).inserted {
                    lines.append(text)
                }
            }
        }
        for name in block.names {
            let label = Self.scriptSourceLabel(name.source)
            if !label.isEmpty && seen.insert(label).inserted {
                lines.append(label)
            }
        }
        if StavelessFont.isStavelessScript(block.scriptId) {
            let fontLabel = "BabelStone Runic Staveless v3.002 (OFL 1.1)"
            if seen.insert(fontLabel).inserted {
                lines.append(fontLabel)
            }
        }
        return lines
    }

    private static func scriptSourceLabel(_ id: String) -> String {
        switch id {
        case "rundata": return "Samnordisk runtextdatabas (Rundata 3.1)"
        case "unicode-runic": return "Unicode Runic block"
        case "unicode-l2-24-129": return "Unicode L2/24-129"
        case "babelstone-staveless": return "BabelStone Runic Staveless v3.002 (OFL 1.1)"
        case "wikipedia-elder-futhark": return "Wikipedia (Elder Futhark)"
        case "wikipedia-younger-futhark": return "Wikipedia (Younger Futhark)"
        case "wikipedia-anglo-saxon-runes": return "Wikipedia (Anglo-Saxon runes)"
        case "wikipedia-eihwaz": return "Wikipedia (Eihwaz)"
        default: return id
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

    private func kenningSourceLabel(_ k: LoreKenning) -> String {
        if let sid = k.stanzaId {
            if sid.hasPrefix("icelandic.") { return "Icelandic" }
            if sid.hasPrefix("norwegian.") { return "Norwegian" }
            if sid.hasPrefix("old-english.") { return "Old English" }
        }
        return k.inscriptionSignum ?? ""
    }
}
