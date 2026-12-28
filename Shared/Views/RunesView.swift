import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RunesView: View {
    @Environment(RunatalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    public let useSplitLayout: Bool

    public init(useSplitLayout: Bool) {
        self.useSplitLayout = useSplitLayout
    }

    public var body: some View {
        if useSplitLayout {
            HStack(spacing: 0) {
                runeListPane
                    .frame(minWidth: 320, idealWidth: 380, maxWidth: 440)
                Divider()
                Group {
                    if let id = store.selectedRuneId, let block = store.runeBlock(for: id) {
                        RuneDetailView(block: block)
                    } else {
                        ContentUnavailableView("Select a rune", systemImage: "character")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(WurdaColor.bgPage)
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        } else {
            runeListPane
                .navigationTitle("Runes")
                .background(WurdaColor.bgPage)
                .navigationDestination(for: String.self) { letterId in
                    if let block = store.runeBlock(for: letterId) {
                        RuneDetailView(block: block)
                    }
                }
        }
    }

    private var runeListPane: some View {
        @Bindable var bindable = store
        let letters = store.letters(for: store.currentScriptId)
        let columns = dynamicTypeSize.isAccessibilitySize ? 2 : (store.selectedScriptTab == .younger ? 3 : 4)
        let gridItems = Array(repeating: GridItem(.flexible(), spacing: WurdaSpace.s2 + 2), count: columns)

        return ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                Picker("Alphabet", selection: $bindable.selectedScriptTab) {
                    ForEach(RuneScriptTab.allCases) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                Text(scriptCaption)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)

                if store.selectedScriptTab == .younger {
                    Picker("Younger form", selection: $bindable.youngerForm) {
                        ForEach(YoungerForm.allCases) { form in
                            Text(form.title).tag(form)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if store.selectedScriptTab == .angloSaxon || store.selectedScriptTab == .medieval {
                    LazyVGrid(columns: gridItems, spacing: WurdaSpace.s2 + 2) {
                        ForEach(letters, id: \.id) { letter in
                            runeTile(letter, scriptId: store.currentScriptId)
                        }
                    }
                } else {
                    ForEach(groupedByAett(letters), id: \.title) { group in
                        VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                            Text(group.title)
                                .wurdaSectionHeadingStyle()
                                .accessibilityAddTraits(.isHeader)

                            LazyVGrid(columns: gridItems, spacing: WurdaSpace.s2 + 2) {
                                ForEach(group.letters, id: \.id) { letter in
                                    runeTile(letter, scriptId: store.currentScriptId)
                                }
                            }
                        }
                    }
                }
            }
            .padding(WurdaSpace.s4)
        }
        .background(WurdaColor.bgPage)
    }

    private var scriptCaption: String {
        if store.selectedScriptTab == .younger {
            switch store.youngerForm {
            case .longBranch:
                return "\(store.selectedScriptTab.caption) Long-branch forms."
            case .shortTwig:
                return "\(store.selectedScriptTab.caption) Short-twig forms."
            case .staveless:
                return "16 runes. Also called Hälsinge runes."
            }
        }
        return store.selectedScriptTab.caption
    }

    private func groupedByAett(_ letters: [ScriptLetter]) -> [(title: String, letters: [ScriptLetter])] {
        if store.selectedScriptTab == .younger {
            let chunks: [(String, Range<Int>)] = [
                ("First ætt", 0..<min(6, letters.count)),
                ("Second ætt", min(6, letters.count)..<min(11, letters.count)),
                ("Third ætt", min(11, letters.count)..<letters.count),
            ]
            return chunks.compactMap { title, range in
                guard !range.isEmpty else { return nil }
                return (title, Array(letters[range]))
            }
        }
        let chunks: [(String, Range<Int>)] = [
            ("First ætt", 0..<min(8, letters.count)),
            ("Second ætt", min(8, letters.count)..<min(16, letters.count)),
            ("Third ætt", min(16, letters.count)..<letters.count),
        ]
        return chunks.compactMap { title, range in
            guard !range.isEmpty else { return nil }
            return (title, Array(letters[range]))
        }
    }

    @ViewBuilder
    private func runeTile(_ letter: ScriptLetter, scriptId: String) -> some View {
        let name = RunatalStore.primaryName(for: letter)
        let uncertain = RunatalStore.isUncertainName(for: letter)
        let isSelected = useSplitLayout && store.selectedRuneId == letter.id
        let glyph = StavelessFont.isStavelessScript(scriptId)
            ? StavelessFont.displayText(letter.char ?? "")
            : (letter.char ?? "")

        let tileContent = VStack(spacing: WurdaSpace.s1) {
            Text(glyph)
                .runatalRunicFont(scriptId: scriptId, baseSize: 28, relativeTo: .title2)
                .foregroundStyle(isSelected ? WurdaColor.accent : WurdaColor.textPrimary)
                .minimumScaleFactor(0.7)
            Text(name)
                .font(WurdaTypography.custom(WurdaFonts.sourceSerifRegular, size: 13, relativeTo: .caption))
                .foregroundStyle(WurdaColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Text(uncertain ? "uncertain" : " ")
                .font(WurdaTypography.custom(WurdaFonts.interMedium, size: 9, relativeTo: .caption2))
                .foregroundStyle(WurdaColor.textMuted)
                .opacity(uncertain ? 1 : 0)
                .accessibilityHidden(!uncertain)
        }
        .frame(maxWidth: .infinity, minHeight: 88)
        .padding(.vertical, WurdaSpace.s2)
        .padding(.horizontal, WurdaSpace.s1)
        .background(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(isSelected ? WurdaColor.accent.opacity(0.10) : WurdaColor.bgCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .stroke(isSelected ? WurdaColor.accent : WurdaColor.border, lineWidth: isSelected ? 1.5 : 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(RunatalStore.spokenName(for: letter))
        .accessibilityAddTraits(.isButton)

        if useSplitLayout {
            Button {
                store.selectedRuneId = letter.id
            } label: {
                tileContent
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: letter.id) {
                tileContent
            }
            .buttonStyle(.plain)
        }
    }
}
