import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct FindsView: View {
    @Environment(RunatalStore.self) private var store

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                ForEach(FindSection.allCases) { section in
                    let items = store.finds(in: section)
                    if !items.isEmpty {
                        SectionCard(title: section.title) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, find in
                                if idx > 0 {
                                    Divider()
                                }
                                NavigationLink(value: find.id) {
                                    findRow(find)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Text("Runes are drawn in a standard form. Based on the Scandinavian Runic-text Database, Uppsala University (ODbL).")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle("Finds")
        .navigationDestination(for: String.self) { findId in
            if let find = store.finds.first(where: { $0.id == findId }) {
                FindDetailView(find: find)
            }
        }
    }

    private func findRow(_ find: LoadedFind) -> some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s1) {
            if let runes = find.inscription.runes, !runes.isEmpty {
                Text(runes)
                    .wurdaRunicFont(baseSize: 19, relativeTo: .body)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .lineLimit(1)
            }
            Text(find.spec.displayTitle)
                .font(WurdaTypography.bodySemibold)
                .foregroundStyle(WurdaColor.textPrimary)
            Text(find.metadataLine)
                .font(WurdaTypography.small)
                .foregroundStyle(WurdaColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, WurdaSpace.s1)
        .contentShape(Rectangle())
    }
}

public struct FindDetailView: View {
    @Environment(RunatalStore.self) private var store
    public let find: LoadedFind

    public init(find: LoadedFind) {
        self.find = find
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Text(find.metadataLine)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)

                // Dark hero panel
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    if let runes = find.inscription.runes, !runes.isEmpty {
                        Text(runes)
                            .wurdaRunicFont(baseSize: 28, relativeTo: .title2)
                            .foregroundStyle(WurdaColor.runePanelFg)
                            .textSelection(.enabled)
                    }
                    if let proposed = find.spec.proposedReading {
                        Text(proposed)
                            .font(WurdaTypography.lemmaList)
                            .foregroundStyle(WurdaColor.runePanelFg)
                        RunatalStatusPill("proposed reading")
                    }
                    if find.hasMissingRunes {
                        Text("Some runes of this inscription can't be shown yet.")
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

                // N A104 kennings linking to each rune
                if find.id == "n-a104", !store.na104Kennings.isEmpty {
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

                // Text / Transliteration / Reading
                SectionCard(title: "Text") {
                    if let norm = find.normalisedReading {
                        Text(norm)
                            .font(WurdaTypography.lemmaForm)
                            .foregroundStyle(WurdaColor.textPrimary)
                            .textSelection(.enabled)
                    }
                    if let reading = find.displayReading {
                        Text("\(reading.label): \(reading.text)")
                            .font(WurdaTypography.body)
                            .foregroundStyle(WurdaColor.textSecondary)
                    }
                    Text("Transliteration: \(find.inscription.transliteration)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                        .textSelection(.enabled)
                }

                // Icelandic parallels on N A104
                if find.id == "n-a104", !store.icelandicParallels.isEmpty {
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

                Text("Based on the Scandinavian Runic-text Database, Uppsala University (ODbL)")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textMuted)
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
        .navigationTitle(find.spec.displayTitle)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
    }
}
