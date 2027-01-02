import SwiftUI
import Wurda
import WurdaDesign

@main
struct RunatalWatchApp: App {
    @State private var store = RunatalStore()

    init() {
        WurdaFonts.registerAll()
        StavelessFont.registerIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            WatchRunesRootView()
                .environment(store)
        }
    }
}

#if DEBUG
private struct DebugWatchTarget: Hashable {
    let tab: RuneScriptTab
    let youngerForm: YoungerForm
}
#endif

struct WatchRunesRootView: View {
    @Environment(RunatalStore.self) private var store
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch store.loadState {
                case .loading:
                    ProgressView("Runes")
                case .failed(let message):
                    VStack(spacing: 8) {
                        Text(message)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                        Button("Try again") {
                            Task { await store.retryLoad() }
                        }
                        .font(.footnote)
                    }
                case .ready:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(RuneScriptTab.allCases) { tab in
                                NavigationLink(value: tab) {
                                    HStack {
                                        Text(tab.title)
                                            .font(WurdaTypography.bodySemibold)
                                        Spacer()
                                        Text("\(store.letters(for: tab.defaultScriptId).count)")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                    .navigationTitle("Runes")
                }
            }
            .navigationDestination(for: RuneScriptTab.self) { tab in
                WatchRuneGridView(tab: tab)
            }
            #if DEBUG
            .navigationDestination(for: DebugWatchTarget.self) { target in
                WatchRuneGridView(tab: target.tab, initialYoungerForm: target.youngerForm)
            }
            .navigationDestination(for: String.self) { id in
                if let block = store.runeBlock(for: id) {
                    WatchRuneDetailView(block: block)
                }
            }
            #endif
        }
        .tint(WurdaColor.accent)
        .task {
            await store.loadIfNeeded()
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let idx = args.firstIndex(of: "--watch-script"), idx + 1 < args.count {
                switch args[idx + 1] {
                case "elder": path.append(DebugWatchTarget(tab: .elder, youngerForm: .longBranch))
                case "younger": path.append(DebugWatchTarget(tab: .younger, youngerForm: .longBranch))
                case "staveless": path.append(DebugWatchTarget(tab: .younger, youngerForm: .staveless))
                case "medieval": path.append(DebugWatchTarget(tab: .medieval, youngerForm: .longBranch))
                case "anglo": path.append(DebugWatchTarget(tab: .angloSaxon, youngerForm: .longBranch))
                default: break
                }
            } else if let idx = args.firstIndex(of: "--rune"), idx + 1 < args.count {
                path.append(args[idx + 1])
            }
            #endif
        }
    }
}

struct WatchRuneGridView: View {
    @Environment(RunatalStore.self) private var store
    let tab: RuneScriptTab
    @State private var youngerForm: YoungerForm
    @State private var showFormPicker = false

    init(tab: RuneScriptTab, initialYoungerForm: YoungerForm = .longBranch) {
        self.tab = tab
        self._youngerForm = State(initialValue: initialYoungerForm)
    }

    private var activeScriptId: String {
        tab == .younger ? youngerForm.scriptId : tab.defaultScriptId
    }

    var body: some View {
        let scriptId = activeScriptId
        let letters = store.letters(for: scriptId)
        ScrollView {
            VStack(spacing: 6) {
                if tab == .younger {
                    Button {
                        showFormPicker = true
                    } label: {
                        HStack {
                            Text(youngerForm.title)
                                .font(.footnote.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Younger form: \(youngerForm.title)")
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(letters, id: \.id) { letter in
                        let glyph = StavelessFont.isStavelessScript(scriptId)
                            ? StavelessFont.displayText(letter.char ?? "")
                            : (letter.char ?? "")
                        NavigationLink(value: letter.id) {
                            VStack(spacing: 1) {
                                Text(glyph)
                                    .runatalRunicFont(scriptId: scriptId, baseSize: 22, relativeTo: .title3)
                                Text(RunatalStore.primaryName(for: letter))
                                    .font(.caption2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.10)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(RunatalStore.spokenName(for: letter))
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle(tab.title)
        .sheet(isPresented: $showFormPicker) {
            List(YoungerForm.allCases) { form in
                Button {
                    youngerForm = form
                    showFormPicker = false
                } label: {
                    HStack {
                        Text(form.title)
                        Spacer()
                        if form == youngerForm {
                            Image(systemName: "checkmark")
                                .foregroundStyle(WurdaColor.accent)
                        }
                    }
                }
            }
            .navigationTitle("Form")
        }
        .navigationDestination(for: String.self) { id in
            if let block = store.runeBlock(for: id) {
                WatchRuneDetailView(block: block)
            }
        }
    }
}

struct WatchRuneDetailView: View {
    @Environment(RunatalStore.self) private var store
    let block: RuneBlock

    var body: some View {
        let name = RunatalStore.primaryName(for: block)
        let cleanedGloss = RuneGlossFormatter.clean(block.meaning?.meanings["en"]?.gloss)
        let stanzaGroups = store.resolvedStanzas(for: block)
        let stanza = stanzaGroups.own.first ?? stanzaGroups.related.first
        let watchKennings = store.presentedKennings(for: block).watchRows(limit: 3)
        let derivedOrigin = store.derivedOriginLink(for: block)
        let glyph = StavelessFont.isStavelessScript(block.scriptId)
            ? StavelessFont.displayText(block.char ?? "")
            : (block.char ?? "")
        let sounds = block.sounds.joined(separator: ", ")

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(glyph)
                        .runatalRunicFont(scriptId: block.scriptId, baseSize: 34, relativeTo: .largeTitle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(WurdaTypography.heading)
                        if !sounds.isEmpty {
                            Text("Sound: \(sounds)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let cleanedGloss {
                    Text(cleanedGloss)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let firstProposal = block.meaning?.competingExplanations.first?.proposal, !firstProposal.isEmpty {
                    Text(firstProposal)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if block.meaning != nil {
                    Text("No agreed meaning.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let origin = derivedOrigin {
                    let note = (origin.link.note ?? "").lowercased()
                    let prefix = note.contains("dotted") ? "Dotted form of" : (note.contains("reversed variant") ? "Reversed variant of" : "Derived from")
                    Text("\(prefix) \(origin.base.char ?? "") \(RunatalStore.primaryName(for: origin.base)).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let stanza {
                    Divider()
                    if block.scriptId == "elder-futhark" && stanzaGroups.own.isEmpty {
                        Text("About the later forms of this rune")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    let shortPoem = stanza.match.poemName.replacingOccurrences(of: " Rune Poem", with: "")
                    Text("\(shortPoem) · \(stanza.sourceRuneChar) \(stanza.sourceRuneName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(RunatalStore.formatVerse(stanza.match.stanza.editionText))
                        .font(WurdaTypography.lemmaForm)
                    if let tr = stanza.match.stanza.translations["en"]?.text, !tr.isEmpty {
                        Text(tr)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if !watchKennings.isEmpty {
                    Divider()
                    Text("Kennings")
                        .font(WurdaTypography.small.weight(.semibold))
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(watchKennings) { item in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.phrase)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                            if let meaning = item.meaning, !meaning.isEmpty {
                                Text(meaning)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .navigationTitle(name)
    }
}
